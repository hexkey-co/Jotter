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

    let dbQueue: DatabaseQueue
    private var cancellableHistoryObservation: AnyDatabaseCancellable?
    private var refreshTask: Task<Void, Never>?
    private var totalPagesTask: Task<Void, Never>?

    /// Opens the user's database.
    convenience init() {
        do {
            self.init(dbQueue: try DatabaseManager().dbQueue)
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
    }

    /// Uses the given database. Tests and previews pass an in-memory one.
    init(dbQueue: DatabaseQueue) {
        logger.info("Initializing AppState")
        self.dbQueue = dbQueue

        // The system font has a private name that NSFont(name:) does not reliably accept
        let systemFont = NSFont.systemFont(ofSize: fontSize)
        _noteFont = fontName == systemFont.fontName
            ? systemFont
            : NSFont(name: fontName, size: fontSize) ?? systemFont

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

        observeHistory()
    }

    func deleteEntry(_ entry: Entry) {
        do {
            try Queries.deleteEntry(entry, in: dbQueue)
        } catch {
            logger.error("Failed to delete entry: \(error.localizedDescription, privacy: .private)")
            lastError = .deleteFailed(error.localizedDescription)
        }
    }

    /// Saves the note and clears the editor. On failure, sets `lastError` and keeps the text.
    ///
    /// - Returns: `true` if the note was saved
    @discardableResult
    func saveNoteContent() -> Bool {
        do {
            try Queries.saveNote(content: noteContent, in: dbQueue)
            noteContent = ""
            lastError = nil
            return true
        } catch {
            logger.error("Failed to save note: \(error.localizedDescription, privacy: .private)")
            lastError = .saveFailed(error.localizedDescription)
            return false
        }
    }

    func updateHistoryFilterDates(_ filterType: HistoryFilterType) {
        guard let range = filterType.dateRange(from: historyFilter.fromDate, to: historyFilter.toDate) else { return }
        historyFilter.fromDate = range.from
        historyFilter.toDate = range.to
    }

    private func updateTotalPages() {
        totalPagesTask?.cancel()
        totalPagesTask = Task { @MainActor [weak self, historyFilter, pagination, dbQueue] in
            let totalPages: Int
            do {
                totalPages = try await Queries.fetchTotalPages(
                    filter: historyFilter,
                    pageSize: pagination.pageSize,
                    in: dbQueue
                )
            } catch {
                logger.error("Failed to update total pages: \(error.localizedDescription, privacy: .private)")
                totalPages = 1
            }
            guard let self, !Task.isCancelled else { return }

            self.pagination.totalPages = totalPages
            // Deleting the last note of the last page leaves the current page out of range
            if self.pagination.currentPage >= totalPages {
                self.pagination.currentPage = totalPages - 1
                self.observeHistory()
            }
        }
    }

    func observeHistory() {
        cancellableHistoryObservation?.cancel()

        let observation = Queries.historyObservation(filter: historyFilter, pagination: pagination)

        // Immediately query and update noteHistory to ensure view updates even if observation doesn't fire
        do {
            let immediateResults = try Queries.fetchHistory(filter: historyFilter, pagination: pagination, in: dbQueue)
            self.noteHistory = immediateResults
            self.updateTotalPages()
        } catch {
            logger.error("Failed to query history: \(error.localizedDescription, privacy: .private)")
        }

        cancellableHistoryObservation = observation.start(
            in: dbQueue,
            onError: { error in
                logger.error("Failed to observe history: \(error.localizedDescription, privacy: .private)")
            },
            onChange: { [weak self] noteHistory in
                self?.noteHistory = noteHistory
                self?.updateTotalPages()
            }
        )
    }

    func refreshHistory() {
        refreshTask?.cancel()

        refreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(UITiming.historyRefreshDebounce * 1_000_000_000))

            if !Task.isCancelled {
                self?.pagination.reset()
                self?.observeHistory()
            }
        }
    }

    func searchTags(prefix: String) async -> [String] {
        do {
            return try await Queries.searchTags(prefix: prefix, in: dbQueue)
        } catch {
            logger.error("Failed to search tags: \(error.localizedDescription, privacy: .private)")
            return []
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
                    logger.info("Export successful to \(url.path, privacy: .private)")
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
    /// An existing file is overwritten, which the save panel has already confirmed.
    func exportDatabase() {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.database]
        savePanel.nameFieldStringValue = "jotter-backup.sqlite"
        savePanel.message = "Export SQLite database"

        savePanel.begin { [weak self] response in
            guard response == .OK, let url = savePanel.url, let self = self else { return }

            Task.detached {
                do {
                    let sourceURL = URL(fileURLWithPath: self.dbQueue.path)
                    // Read inside a database access, so no write can land halfway through
                    let data = try await self.dbQueue.read { _ in try Data(contentsOf: sourceURL) }
                    try data.write(to: url)
                    logger.info("Database export successful to \(url.path, privacy: .private)")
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
        let appState = emptyMock()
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
        let appState = emptyMock()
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
        // An in-memory database cannot fail to open
        AppState(dbQueue: try! DatabaseQueue())
    }
}
