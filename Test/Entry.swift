//
//  Entry.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import SwiftUI
import GRDB

class Entry:
        Identifiable,
        Hashable,
        Decodable,
        Encodable,
        FetchableRecord,
        EncodableRecord,
        PersistableRecord,
        TableRecord
{
    let id: UUID
    
    let note: String
    let date: Date
    
    init(id: UUID = .init(), note: String, date: Date) {
        self.id = id
        self.note = note
        self.date = date
    }
    
    convenience init(note: String) {
        self.init(note: note, date: .init())
    }
    
    static func == (lhs: Entry, rhs: Entry) -> Bool {
        return
            lhs.id == rhs.id &&
            lhs.date == rhs.date &&
            // Leave the note to the end since it's the "slower comparison"
            lhs.note == rhs.note
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
        hasher.combine(note)
        hasher.combine(date)
    }
    
    struct View: SwiftUI.View {
        let entry: Entry
        
        let dateFormatter = {
            var formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd @ HH:mm"
            return formatter
        }()

        var body: some SwiftUI.View {
            HStack {
                Text("\(dateFormatter.string(from: entry.date)) —")
                    .fontDesign(.monospaced)
                Text(entry.note)
                    .fontDesign(.rounded)
            }
        }
    }
}

extension Entry {
    static func mock() -> Entry {
        return Entry(note: "this is a mock")
    }
}

#Preview {
    Entry.View(entry: .mock())
}
