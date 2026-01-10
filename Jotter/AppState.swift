import Foundation
import Combine
import SwiftUI
import UniformTypeIdentifiers
import OSLog

import GRDB
import KeyboardShortcuts

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "AppState")

/// Main application state managing notes, history, and database operations.
///
/// This class serves as the central data store for the Jotter application, handling:
/// - Note content and history management
/// - Filtering, pagination, and tag search
/// - Export functionality
/// - Font preferences
///
/// Threading model:
/// - All `@Published` properties must be accessed/modified on the main thread
/// - Database operations are delegated to background threads to avoid blocking UI
class AppState: ObservableObject {
    @Published var noteContent: String = .init()
    @Published var noteHistory: [Entry] = .init()
    @Published var lastError: AppError?

    // History filtering and pagination
    @Published var historyFilter: HistoryFilter = .default
    @Published var pagination: PaginationState = .default

    // Quick Recall
    @Published var quickRecallNotes: [Entry] = []
    @AppStorage("quickRecallLimit") var quickRecallLimit: Int = 5

    @AppStorage("noteFontName") private var fontName: String = NSFont.systemFont(ofSize: FontSize.default).fontName
    @AppStorage("noteFontSize") private var fontSize: Double = FontSize.default
    @Published private(set) var _noteFont: NSFont = .systemFont(ofSize: FontSize.default)
    var noteFont: Binding<NSFont> {
        .init(
            get: { self._noteFont },
            set: {
                self._noteFont = $0
                self.fontName = $0.fontName
                self.fontSize = $0.pointSize
            }
        )
    }

    private let dbManager: DatabaseManager
    var dbQueue: DatabaseQueue { dbManager.dbQueue }
    private var cancellableHistoryObservation: AnyDatabaseCancellable?
    private var refreshTask: Task<Void, Never>?

    init() {
        logger.info("Initializing AppState")

        do {
            self.dbManager = try DatabaseManager()
        } catch {
            Self.showFatalError(
                "Database Initialization Failed",
                message: "Cannot open database: \(error.localizedDescription)",
                suggestions: [
                    "Check if the database file is corrupted",
                    "Verify disk space is available",
                    "Check file permissions for the database directory",
                    "Try backing up and renaming the database file to force recreation"
                ]
            )
        }
        
        do {
            try MigrationsManager.migrate(dbQueue)
        } catch {
            Self.showFatalError(
                "Database Migration Failed",
                message: "Cannot upgrade database schema: \(error.localizedDescription)",
                suggestions: [
                    "Your existing data is safe and has NOT been modified",
                    "Back up the database file before attempting repairs",
                    "Check application logs for detailed migration errors",
                    "Contact support with the error message if issue persists"
                ]
            )
        }

        logger.debug("Setting up history observation")
        observeHistory()

        logger.info("AppState initialization complete")
    }

    func deleteEntry(_ entry: Entry) {
        do {
            try Queries.deleteEntry(entry, in: dbQueue)
        } catch {
            logger.error("Failed to delete entry: \(error.localizedDescription, privacy: .private)")
            lastError = .deleteFailed(error.localizedDescription)
        }
    }

    func saveNoteContent() {
        do {
            try Queries.saveNote(content: noteContent, in: dbQueue)
            noteContent = ""
            lastError = nil
        } catch {
            logger.error("Failed to save note: \(error.localizedDescription, privacy: .private)")
            lastError = .saveFailed(error.localizedDescription)
        }
    }

    func updateHistoryFilterDates(_ filterType: HistoryFilterType) {
        logger.debug("[updateHistoryFilterDates] Called with filterType: \(filterType.rawValue, privacy: .public)")

        guard let range = filterType.dateRange(from: historyFilter.fromDate, to: historyFilter.toDate) else {
            logger.debug("[updateHistoryFilterDates] No date range (All Time), setting to distantPast/distantFuture")
            historyFilter.fromDate = Date.distantPast
            historyFilter.toDate = Date.distantFuture
            return
        }
        logger.debug("[updateHistoryFilterDates] Setting dates: from=\(range.from, privacy: .public), to=\(range.to, privacy: .public)")
        historyFilter.fromDate = range.from
        historyFilter.toDate = range.to
    }

    private func updateTotalPages() {
        Task.detached { [weak self] in
            guard let self = self else { return }
            do {
                let totalPages = try await Queries.fetchTotalPages(
                    filter: self.historyFilter,
                    pageSize: self.pagination.pageSize,
                    in: self.dbQueue
                )
                await MainActor.run {
                    self.pagination.totalPages = totalPages
                }
            } catch {
                logger.error("Failed to update total pages: \(error.localizedDescription, privacy: .private)")
                await MainActor.run {
                    self.pagination.totalPages = 1
                }
            }
        }
    }

    func observeHistory() {
        cancellableHistoryObservation?.cancel()

        logger.debug("[observeHistory] Creating observation with:")
        logger.debug("  filterType: \(self.historyFilter.type.rawValue, privacy: .public)")
        logger.debug("  fromDate: \(self.historyFilter.fromDate, privacy: .public)")
        logger.debug("  toDate: \(self.historyFilter.toDate, privacy: .public)")
        logger.debug("  tagSearch: '\(self.historyFilter.tagSearch, privacy: .public)'")
        logger.debug("  currentPage: \(self.pagination.currentPage), pageSize: \(self.pagination.pageSize)")

        let observation = Queries.historyObservation(filter: historyFilter, pagination: pagination)

        // Immediately query and update noteHistory to ensure view updates even if observation doesn't fire
        logger.debug("[observeHistory] Performing immediate query to ensure view update")
        do {
            let immediateResults = try Queries.fetchHistory(filter: historyFilter, pagination: pagination, in: dbQueue)
            logger.debug("[observeHistory] Immediate query returned \(immediateResults.count) entries, updating noteHistory")
            self.noteHistory = immediateResults
            self.updateTotalPages()
        } catch {
            logger.error("[observeHistory] Immediate query failed: \(error.localizedDescription, privacy: .private)")
        }
        
        cancellableHistoryObservation = observation.start(
            in: dbQueue,
            onError: { error in
                logger.error("Failed to observe history: \(error.localizedDescription, privacy: .private)")
            },
            onChange: { [weak self] noteHistory in
                logger.debug("[observeHistory] onChange fired with \(noteHistory.count) entries")
                self?.noteHistory = noteHistory
                logger.debug("[observeHistory] Updated noteHistory property")
                self?.updateTotalPages()
            }
        )
        logger.debug("[observeHistory] Observation started")
    }

    func refreshHistory() {
        let currentFilter = historyFilter.type
        logger.debug("[refreshHistory] Called with filter: \(currentFilter.rawValue, privacy: .public)")

        refreshTask?.cancel()

        refreshTask = Task { @MainActor [weak self] in
            logger.debug("[refreshHistory] Task started, sleeping for \(UITiming.historyRefreshDebounce)s")
            try? await Task.sleep(nanoseconds: UInt64(UITiming.historyRefreshDebounce * 1_000_000_000))

            if !Task.isCancelled {
                logger.debug("[refreshHistory] Task not cancelled, resetting pagination and observing")
                self?.pagination.reset()
                self?.observeHistory()
            } else {
                logger.debug("[refreshHistory] Task was cancelled")
            }
        }
    }

    private func encodeHistory(as format: SupportedExtensions, interval: ExportTimeInterval) throws -> Data {
        let entries = try Queries.fetchAllEntries(dateRange: interval.dateRange, in: dbQueue)

        switch format {
        case .json:
            struct ExportEntry: Encodable {
                let note: String
                let date: Date
            }
            let exportEntries = entries.map { ExportEntry(note: $0.note, date: $0.date) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            return try encoder.encode(exportEntries)

        case .txt:
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "HH:mm @ yyyy-MM-dd"
            let text = entries
                .map { "\(dateFormatter.string(from: $0.date)) — \($0.note)" }
                .joined(separator: "\n\n---\n\n")
            return text.data(using: .utf8) ?? Data()
        }
    }

    func fetchQuickRecallNotes() {
        Task.detached { [weak self] in
            guard let self = self else { return }
            do {
                let entries = try await Queries.fetchQuickRecallNotes(limit: self.quickRecallLimit, in: self.dbQueue)
                await MainActor.run {
                    self.quickRecallNotes = entries
                }
            } catch {
                logger.error("Failed to fetch quick recall notes: \(error.localizedDescription, privacy: .private)")
                await MainActor.run {
                    self.quickRecallNotes = []
                }
            }
        }
    }

    func exportData(format: SupportedExtensions = .json, interval: ExportTimeInterval = .allTime) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [format.typeIdentifier]
        savePanel.nameFieldStringValue = format.exportFilename()
        savePanel.message = "Export your Jotter history"

        savePanel.begin { [weak self] response in
            guard response == .OK, let url = savePanel.url, let self = self else { return }

            Task.detached {
                do {
                    let data = try self.encodeHistory(as: format, interval: interval)
                    try data.write(to: url)
                    logger.debug("Export successful to \(url.path, privacy: .private)")
                } catch {
                    logger.error("Failed to export data: \(error.localizedDescription, privacy: .private)")
                    await MainActor.run {
                        self.lastError = .exportFailed(error.localizedDescription)
                        let alert = NSAlert()
                        alert.messageText = "Export Failed"
                        alert.informativeText = error.localizedDescription
                        alert.alertStyle = .warning
                        alert.addButton(withTitle: "OK")
                        alert.runModal()
                    }
                }
            }
        }
    }

    /// Exports the SQLite database file to a user-selected location
    ///
    /// Presents a save panel to let the user choose where to save the database file.
    /// The database is copied to the selected location, preserving the original.
    func exportDatabase() {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.database]
        savePanel.nameFieldStringValue = "jotter-backup.sqlite"
        savePanel.message = "Export SQLite database"

        savePanel.begin { [weak self] response in
            guard response == .OK, let url = savePanel.url, let self = self else { return }

            Task.detached {
                do {
                    let sourceURL = self.dbManager.databaseURL
                    try FileManager.default.copyItem(at: sourceURL, to: url)
                    logger.debug("Database export successful to \(url.path, privacy: .private)")
                } catch {
                    logger.error("Failed to export database: \(error.localizedDescription, privacy: .private)")
                    await MainActor.run {
                        self.lastError = .exportFailed(error.localizedDescription)
                        let alert = NSAlert()
                        alert.messageText = "Database Export Failed"
                        alert.informativeText = error.localizedDescription
                        alert.alertStyle = .warning
                        alert.addButton(withTitle: "OK")
                        alert.runModal()
                    }
                }
            }
        }
    }

    /// Resets all settings to their default values
    ///
    /// This includes:
    /// - Font settings (name and size)
    /// - Quick recall limit
    /// - Keyboard shortcuts
    ///
    /// Note: This does not reset the "Open at Login" setting, which must be managed separately
    /// through the Settings UI due to system service registration requirements.
    func resetSettings() {
        // Reset font to system default
        let defaultFont = NSFont.systemFont(ofSize: FontSize.default)
        fontName = defaultFont.fontName
        fontSize = FontSize.default
        _noteFont = defaultFont

        // Reset quick recall limit
        quickRecallLimit = 5

        // Reset keyboard shortcuts to defaults
        KeyboardShortcuts.reset(.showNotes)
        KeyboardShortcuts.reset(.quickRecall)
        KeyboardShortcuts.reset(.showHistory)

        logger.info("Settings reset to defaults")
    }

    private static func showFatalError(_ title: String, message: String, suggestions: [String] = []) -> Never {
        logger.error("\(title, privacy: .public): \(message, privacy: .private)")

        let alert = NSAlert()
        alert.messageText = title
        alert.alertStyle = .critical

        var fullMessage = message
        if !suggestions.isEmpty {
            fullMessage += "\n\nSuggested actions:"
            for (index, suggestion) in suggestions.enumerated() {
                fullMessage += "\n\(index + 1). \(suggestion)"
            }
        }
        fullMessage += "\n\nYour data is preserved on disk. Please resolve the issue and restart the application."

        alert.informativeText = fullMessage
        alert.addButton(withTitle: "Quit")
        alert.runModal()
        fatalError("\(title): \(message)")
    }
}

extension AppState {
    static func mock() -> AppState {
        let appState = AppState()
        do {
            try appState.dbQueue.write { db in
                let date = Date()
                try Entry(note: "hey man\nmultiline", date: date.addingTimeInterval(30)).insert(db)
                try Entry(note: "hey man", date: date.addingTimeInterval(60)).insert(db)
                try Entry(note: "hey man", date: date.addingTimeInterval(120)).insert(db)
                try Entry(note: "hey man", date: date.addingTimeInterval(150)).insert(db)
            }
        } catch {
            logger.error("Failed to create mock data: \(error.localizedDescription, privacy: .private)")
            // Return appState with empty database rather than crashing
        }
        return appState
    }

    static func largeMock() -> AppState {
        let appState = AppState()
        do {
            try appState.dbQueue.write { db in
                let now = Date()

                // Create 1500 entries spread across different time periods
                for i in 0..<1500 {
                    let daysAgo = Double(i) / 100.0  // Spread across ~15 days
                    let timeOffset = -daysAgo * 24 * 60 * 60
                    let note = "Note #\(i + 1)" + (i % 10 == 0 ? "\nMultiline entry" : "")
                    try Entry(note: note, date: now.addingTimeInterval(timeOffset)).insert(db)
                }
            }
        } catch {
            logger.error("Failed to create large mock data: \(error.localizedDescription, privacy: .private)")
            // Return appState with partial or empty database rather than crashing
        }
        return appState
    }

    static func emptyMock() -> AppState {
        .init()
    }
}
