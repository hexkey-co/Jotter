//
//  AppState.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine
import SwiftUI

import GRDB
import RichTextKit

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
    
    // Duplicating this is less work than creating a custom container for UserDefaults
    @AppStorage("historyFontName") private var historyFontName: String = NSFont.systemFont(ofSize: DEFAULT_FONT_SIZE).fontName
    @AppStorage("historyFontSize") private var historyFontSize: Double = DEFAULT_FONT_SIZE
    @Published private(set) var _historyNoteFont: NSFont = .systemFont(ofSize: DEFAULT_FONT_SIZE)
    var historyNoteFont: Binding<NSFont> {
        .init(
            get: { self._historyNoteFont },
            set: {
                self._historyNoteFont = $0
                self.historyFontName = $0.fontName
                self.historyFontSize = $0.pointSize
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
}
