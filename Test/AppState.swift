//
//  AppState.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine
import GRDB

class AppState: ObservableObject {
    @Published var noteContent: String = .init()
    
    @Published var noteHistory: [Entry] = .init()
    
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
