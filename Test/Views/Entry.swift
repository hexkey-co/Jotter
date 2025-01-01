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
        @StateObject var appState: AppState
        
        @State private var isHovered: Bool = false
        
        let dateFormatter = {
            var formatter = DateFormatter()
            formatter.dateFormat = "HH:mm @ yyyy-MM-dd"
            return formatter
        }()

        var body: some SwiftUI.View {
            HStack {
                Text(entry.note)
                    .fontDesign(.rounded)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                
                Button {
                    let clipboard = NSPasteboard.general
                    // Not quite sure why I need to clear the contents before setting the string
                    clipboard.clearContents()
                    clipboard.setString(entry.note, forType: .string)
                } label: {
                    Image(systemName: "document.on.document")
                }
                .disabled(!isHovered)
                .buttonStyle(.borderless)
                
                Button {
                    try! appState.dbQueue.write { db -> Void in
                        try! entry.delete(db)
                    }
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(!isHovered)
                .buttonStyle(.borderless)
                
                Text("\(dateFormatter.string(from: entry.date))")
                    .fontDesign(.monospaced)

            }
            .onHover { hovered in
                isHovered = hovered
            }
        }
    }
}

extension Entry {
    static func mock() -> Entry {
        return Entry(note: "this is a\nmultiline mock")
    }
}

#Preview {
    Entry.View(entry: .mock(), appState: .mock())
}
