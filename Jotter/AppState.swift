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

private let NOTES_DB_NAME = "notes.sqlite"

class AppState: ObservableObject {
    @Published var noteContent: String = .init()
    @Published var noteHistory: [Entry] = .init()
    @Published var saveError: String?

    // History filtering
    @Published var historyFilterType: HistoryFilterType = .allTime
    @Published var historyFilterFromDate: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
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
            showFatalError("Initialization Failed", message: "Cannot create application support directory: \(error.localizedDescription)")
        }

        let dbURL = appSupportURL.appendingPathComponent(NOTES_DB_NAME)
        logger.info("Database location: \(dbURL.path, privacy: .public)")

        do {
            self.dbQueue = try DatabaseQueue(path: dbURL.path)
        } catch {
            showFatalError("Database Initialization Failed", message: "Cannot initialize database: \(error.localizedDescription)")
        }

        do {
            try dbQueue.write { db in
                #if DEBUG
                if try db.tableExists("entry") {
                    logger.debug("[DEBUG MODE] Dropping existing 'entry' table")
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
            showFatalError("Database Setup Failed", message: "Cannot setup database schema: \(error.localizedDescription)")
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
                saveError = nil
                logger.debug("Note saved successfully")
            }
        } catch {
            logger.error("Failed to save note: \(error.localizedDescription)")
            saveError = error.localizedDescription
        }
    }

    private var currentFilterDateRange: (from: Date, to: Date)? {
        let now = Date()
        let calendar = Calendar.current

        switch historyFilterType {
        case .allTime:
            return nil
        case .last24Hours:
            return (from: now.addingTimeInterval(-24 * 60 * 60), to: now)
        case .yesterday:
            let startOfToday = calendar.startOfDay(for: now)
            let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
            return (from: startOfYesterday, to: startOfToday)
        case .last7Days:
            return (from: now.addingTimeInterval(-7 * 24 * 60 * 60), to: now)
        case .custom:
            return (from: historyFilterFromDate, to: historyFilterToDate)
        }
    }

    func updateHistoryFilterDates(_ filterType: HistoryFilterType) {
        let now = Date()
        let calendar = Calendar.current

        switch filterType {
        case .allTime:
            historyFilterFromDate = Date.distantPast
            historyFilterToDate = Date.distantFuture
        case .last24Hours:
            historyFilterFromDate = now.addingTimeInterval(-24 * 60 * 60)
            historyFilterToDate = now
        case .yesterday:
            let startOfToday = calendar.startOfDay(for: now)
            historyFilterFromDate = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
            historyFilterToDate = startOfToday
        case .last7Days:
            historyFilterFromDate = now.addingTimeInterval(-7 * 24 * 60 * 60)
            historyFilterToDate = now
        case .custom:
            // Don't auto-update for custom - user sets the dates manually
            break
        }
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
        savePanel.nameFieldStringValue = exportFilename(format)
        savePanel.message = "Export your Jotter history"

        savePanel.begin { response in
            guard response == .OK, let url = savePanel.url else { return }

            do {
                let data = try self.encodeHistory(as: format, interval: interval)
                try data.write(to: url)
            } catch {
                let alert = NSAlert()
                alert.messageText = "Export Failed"
                alert.informativeText = error.localizedDescription
                alert.alertStyle = .critical
                alert.addButton(withTitle: "OK")
                alert.runModal()
            }
        }
    }
}

private func showFatalError(_ title: String, message: String) -> Never {
    logger.error("\(title): \(message)")
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = message
    alert.alertStyle = .critical
    alert.addButton(withTitle: "Quit")
    alert.runModal()
    fatalError("\(title): \(message)")
}



enum SupportedExtensions: String {
    case json = "json"
    case txt = "txt"

    var dotted: String {
        switch self {
        case .json:
            return ".json"
        case .txt:
            return ".txt"
        }
    }

    var typeIdentifier: UTType {
        switch self {
        case .json: return UTType.json
        case .txt: return UTType.plainText
        }
    }
}

enum HistoryFilterType: String, CaseIterable {
    case last24Hours = "Last 24 Hours"
    case yesterday = "Yesterday"
    case last7Days = "Last 7 Days"
    case allTime = "All Time"
    case custom = "Custom"
}

enum ExportTimeInterval {
    case allTime
    case last24Hours
    case yesterday
    case last7Days
    case custom(from: Date, to: Date)

    var dateRange: (from: Date, to: Date)? {
        let now = Date()
        let calendar = Calendar.current

        switch self {
        case .allTime:
            return nil
        case .last24Hours:
            return (from: now.addingTimeInterval(-24 * 60 * 60), to: now)
        case .yesterday:
            let startOfToday = calendar.startOfDay(for: now)
            let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
            return (from: startOfYesterday, to: startOfToday)
        case .last7Days:
            return (from: now.addingTimeInterval(-7 * 24 * 60 * 60), to: now)
        case .custom(let from, let to):
            return (from: from, to: to)
        }
    }
}

func exportFilename(_ ext: SupportedExtensions) -> String {
    let dateFormatter = DateFormatter()
    dateFormatter.dateFormat = "yyyy_MM_dd"
    return "jotter_export_\(dateFormatter.string(from: .now))\(ext.dotted)"
}

extension AppState {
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
}
