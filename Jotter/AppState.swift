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

import GRDB

class AppState: ObservableObject {
    @Published var noteContent: String = .init()
    @Published var noteHistory: [Entry] = .init()
    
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
        // TODO: find proper location for DB
        self.dbQueue = try! DatabaseQueue(path: "test.sqlite")
        try! dbQueue.write { db in
            #if DEBUG
            if try! db.tableExists("entry") {
                try db.drop(table: "entry")
            }
            #endif
            if !(try! db.tableExists("entry")) {
                try db.create(table: "entry") { table in
                    table.column("id", .text).primaryKey()
                    table.column("date", .datetime).notNull()
                    table.column("note", .text).notNull()
                }
            }
        }

        // hmmmm
        observeHistory()
    }
    
    
    func saveNoteContent() {
        if !noteContent.isEmpty {
            let entry = Entry(note: noteContent)
            try! dbQueue.write { db in
                try! entry.insert(db)
            }
            noteContent = ""
        }
    }
    
    // Super weird but works, I'm also unsure how performant this is
    func observeHistory() {
        let observation = ValueObservation.tracking { db in
            try Entry
                .order(Column("date"))
                .limit(1000) // TODO: figure out pagination
                .fetchAll(db)
        }
        cancellableHistoryObservation = observation.start(in: dbQueue, onError: { _ in /* TODO: handle error */}, onChange: { [weak self] noteHistory in
            self?.noteHistory = noteHistory
        })
    }

    private func fetchAllEntries() throws -> [Entry] {
        try dbQueue.read { db in
            try Entry
                .order(Column("date"))
                .fetchAll(db)
        }
    }

    private func encodeHistory(as format: SupportedExtensions) throws -> Data {
        let entries = try fetchAllEntries()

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

    func exportData(format: SupportedExtensions = .json) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [format.typeIdentifier]
        savePanel.nameFieldStringValue = exportFilename(format)
        savePanel.message = "Export your Jotter history"

        savePanel.begin { response in
            guard response == .OK, let url = savePanel.url else { return }

            do {
                let data = try self.encodeHistory(as: format)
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
    
    static func emptyMock() -> AppState {
        .init()
    }
}
