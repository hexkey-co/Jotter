//
//  AppState.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine
import SwiftUI
import UniformTypeIdentifiers
import OSLog

import GRDB

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "AppState")

private let NOTES_DB_NAME: String = {
    #if DEBUG
    return "notes_debug.sqlite"
    #else
    return "notes.sqlite"
    #endif
}()

class AppState: ObservableObject {
    // Reads from environment variable RESET_DEBUG_DB
    // Set this in Xcode scheme: Edit Scheme → Run → Arguments → Environment Variables
    // Only active in DEBUG builds to prevent accidental production data loss
    #if DEBUG
    private var shouldResetDebugDB: Bool {
        ProcessInfo.processInfo.environment["RESET_DEBUG_DB"] == "1" ||
        ProcessInfo.processInfo.environment["RESET_DEBUG_DB"]?.lowercased() == "true"
    }
    #endif

    @Published var noteContent: String = .init()
    @Published var noteHistory: [Entry] = .init()
    @Published var lastError: AppError?

    // History filtering
    @Published var historyFilterType: HistoryFilterType = .allTime
    @Published var historyFilterFromDate: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
    @Published var historyFilterToDate: Date = Date()

    // Pagination
    @Published var currentPage: Int = 0
    @Published var totalPages: Int = 0
    let pageSize: Int = 1000

    @AppStorage("noteFontName") private var fontName: String = NSFont.systemFont(ofSize: DEFAULT_FONT_SIZE).fontName
    @AppStorage("noteFontSize") private var fontSize: Double = DEFAULT_FONT_SIZE
    @Published private(set) var _noteFont: NSFont = .systemFont(ofSize: DEFAULT_FONT_SIZE)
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

    init() {
        logger.info("Initializing AppState")

        let fileManager = FileManager.default
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Jotter")

        do {
            try fileManager.createDirectory(at: appSupportURL, withIntermediateDirectories: true)
        } catch {
            Self.showFatalError("Initialization Failed", message: "Cannot create application support directory: \(error.localizedDescription)")
        }

        let dbURL = appSupportURL.appendingPathComponent(NOTES_DB_NAME)
        logger.info("Database location: \(dbURL.path, privacy: .public)")

        do {
            self.dbQueue = try DatabaseQueue(path: dbURL.path)
        } catch {
            Self.showFatalError("Database Initialization Failed", message: "Cannot initialize database: \(error.localizedDescription)")
        }

        do {
            try dbQueue.write { db in
                #if DEBUG
                // Manual reset flag - only drops table when explicitly enabled via environment variable
                if try db.tableExists("entry") && shouldResetDebugDB {
                    logger.warning("[DEBUG MODE] Manually resetting database (RESET_DEBUG_DB environment variable set)")
                    try db.drop(table: "entry")
                }
                #endif

                if !(try db.tableExists("entry")) {
                    logger.info("Creating 'entry' table")
                    try db.create(table: "entry") { table in
                        table.column("id", .text).primaryKey()
                        table.column("date", .datetime).notNull()
                        table.column("note", .text).notNull()
                    }
                } else {
                    logger.debug("'entry' table already exists")
                }
            }
        } catch {
            Self.showFatalError("Database Setup Failed", message: "Cannot setup database schema: \(error.localizedDescription)")
        }

        logger.debug("Setting up history observation")
        observeHistory()

        logger.info("AppState initialization complete")
    }


    func saveNoteContent() {
        do {
            if !noteContent.isEmpty {
                let entry = Entry(note: noteContent)
                try dbQueue.write { db in
                    try entry.insert(db)
                }
                noteContent = ""
                lastError = nil
                logger.debug("Note saved successfully")
            }
        } catch {
            logger.error("Failed to save note: \(error.localizedDescription)")
            lastError = .saveFailed(error.localizedDescription)
        }
    }

    private var currentFilterDateRange: (from: Date, to: Date)? {
        historyFilterType.dateRange(from: historyFilterFromDate, to: historyFilterToDate)
    }

    func updateHistoryFilterDates(_ filterType: HistoryFilterType) {
        guard let range = filterType.dateRange(from: historyFilterFromDate, to: historyFilterToDate) else {
            historyFilterFromDate = Date.distantPast
            historyFilterToDate = Date.distantFuture
            return
        }
        historyFilterFromDate = range.from
        historyFilterToDate = range.to
    }

    private func updateTotalPages() {
        do {
            let count = try dbQueue.read { db in
                var query = Entry.all()
                if let range = currentFilterDateRange {
                    query = query.filter(Column("date") >= range.from && Column("date") <= range.to)
                } else if historyFilterType != .allTime {
                    // Use custom date range when not "All Time"
                    query = query.filter(Column("date") >= historyFilterFromDate && Column("date") <= historyFilterToDate)
                }
                return try query.fetchCount(db)
            }
            totalPages = max(1, (count + pageSize - 1) / pageSize)
        } catch {
            logger.error("Failed to update total pages: \(error.localizedDescription)")
            totalPages = 1
        }
    }

    // Super weird but works, I'm also unsure how performant this is
    func observeHistory() {
        let observation = ValueObservation.tracking { [weak self] db -> [Entry] in
            guard let self = self else { return [] }

            var query = Entry.order(Column("date").desc)

            // Apply date filter
            if let range = self.currentFilterDateRange {
                query = query.filter(Column("date") >= range.from && Column("date") <= range.to)
            } else if self.historyFilterType != .allTime {
                // Use custom date range when not "All Time"
                query = query.filter(Column("date") >= self.historyFilterFromDate && Column("date") <= self.historyFilterToDate)
            }

            // Apply pagination
            let offset = self.currentPage * self.pageSize
            query = query.limit(self.pageSize, offset: offset)

            return try query.fetchAll(db)
        }
        cancellableHistoryObservation = observation.start(
            in: dbQueue,
            onError: { error in
                logger.error("Failed to observe history: \(error.localizedDescription)")
            },
            onChange: { [weak self] noteHistory in
                self?.noteHistory = noteHistory
                self?.updateTotalPages()
            }
        )
    }

    func refreshHistory() {
        currentPage = 0
        observeHistory()
    }

    private func fetchAllEntries(dateRange: (from: Date, to: Date)? = nil) throws -> [Entry] {
        try dbQueue.read { db in
            var query = Entry.order(Column("date").desc)
            if let range = dateRange {
                query = query.filter(Column("date") >= range.from && Column("date") <= range.to)
            }
            return try query.fetchAll(db)
        }
    }

    private func encodeHistory(as format: SupportedExtensions, interval: ExportTimeInterval) throws -> Data {
        let entries = try fetchAllEntries(dateRange: interval.dateRange)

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

    func exportData(format: SupportedExtensions = .json, interval: ExportTimeInterval = .allTime) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [format.typeIdentifier]
        savePanel.nameFieldStringValue = format.exportFilename()
        savePanel.message = "Export your Jotter history"

        savePanel.begin { [weak self] response in
            guard response == .OK, let url = savePanel.url else { return }

            do {
                let data = try self?.encodeHistory(as: format, interval: interval) ?? Data()
                try data.write(to: url)
                logger.debug("Export successful to \(url.path)")
            } catch {
                logger.error("Failed to export data: \(error.localizedDescription)")
                // Update error on main thread since it's @Published
                DispatchQueue.main.async {
                    self?.lastError = .exportFailed(error.localizedDescription)
                }
            }
        }
    }

    private static func showFatalError(_ title: String, message: String) -> Never {
        logger.error("\(title): \(message)")
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.addButton(withTitle: "Quit")
        alert.runModal()
        fatalError("\(title): \(message)")
    }
}

extension AppState {
    #if DEBUG
    static func mock() -> AppState {
        let appState = AppState()
        try! appState.dbQueue.write { db in
            let date = Date()
            try! Entry(note: "hey man\nmultiline", date: date.addingTimeInterval(30)).insert(db)
            try! Entry(note: "hey man", date: date.addingTimeInterval(60)).insert(db)
            try! Entry(note: "hey man", date: date.addingTimeInterval(120)).insert(db)
            try! Entry(note: "hey man", date: date.addingTimeInterval(150)).insert(db)
        }
        return appState
    }

    static func largeMock() -> AppState {
        let appState = AppState()
        try! appState.dbQueue.write { db in
            let now = Date()

            // Create 1500 entries spread across different time periods
            for i in 0..<1500 {
                let daysAgo = Double(i) / 100.0  // Spread across ~15 days
                let timeOffset = -daysAgo * 24 * 60 * 60
                let note = "Note #\(i + 1)" + (i % 10 == 0 ? "\nMultiline entry" : "")
                try! Entry(note: note, date: now.addingTimeInterval(timeOffset)).insert(db)
            }
        }
        return appState
    }

    static func emptyMock() -> AppState {
        .init()
    }
    #endif
}
