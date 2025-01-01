//
//  AppState.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import Combine
import GRDB

class AppState: ObservableObject {
    @Published var noteContent: String = .init()
    @Published var noteHistory: [Entry] = .init()
    
    let dbQueue: DatabaseQueue
    
    init() {
        // TODO: find proper location for DB
        self.dbQueue = try! DatabaseQueue(path: "test.sqlite")
        try! dbQueue.write { db in
            let tableExists = try! db.tableExists("entry")
            #if DEBUG
            if tableExists {
                try db.drop(table: "entry")
            }
            #endif
            if !tableExists {
                try db.create(table: "entry") { table in
                    table.column("id", .text).primaryKey()
                    table.column("date", .datetime).notNull()
                    table.column("note", .text).notNull()
                }
            }
        }
    }
    
    func saveNoteContent() {
        if !noteContent.isEmpty {
            let entry = Entry(note: noteContent)
            try! dbQueue.write { db in
                try! entry.insert(db)
            }
            noteHistory.append(entry)
            noteContent = ""
        }
    }
    
    func queryHistory() -> [Entry] {
        try! dbQueue.read { db in
            try! Entry.order(Column("date")).fetchAll(db)
        }
    }
}

extension AppState {
    static func mock() -> AppState {
        let appState = AppState()
        appState.noteHistory = [
            .init(note: "hey man"),
            .init(note: "hey man"),
            .init(note: "hey man"),
            .init(note: "hey man"),
        ]
        return appState
    }
}
