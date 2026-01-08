//
//  Entry.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import SwiftUI
import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "Entry")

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

    static let tags = hasMany(Tag.self, through: hasMany(EntryTag.self), using: EntryTag.tag)

    init(id: UUID = .init(), note: String, date: Date) {
        self.id = id
        self.note = note
        self.date = date
    }

    convenience init(note: String) {
        self.init(note: note, date: .init())
    }

    // MARK: - Codable
    enum CodingKeys: String, CodingKey {
        case id, note, date
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let uuidString = try? container.decode(String.self, forKey: .id) {
            self.id = UUID(uuidString: uuidString) ?? UUID()
        } else {
            self.id = try container.decode(UUID.self, forKey: .id)
        }
        self.note = try container.decode(String.self, forKey: .note)
        self.date = try container.decode(Date.self, forKey: .date)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id.uuidString, forKey: .id)
        try container.encode(note, forKey: .note)
        try container.encode(date, forKey: .date)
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
        @ObservedObject var appState: AppState

        @State private var lineIsHovered: Bool = false
        @State private var showCopiedFeedback = false
        @State private var showDeleteError = false
        @State private var deleteErrorMessage = ""

        private static let dateFormatter: DateFormatter = {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm @ yyyy-MM-dd"
            return formatter
        }()

        private func deleteEntry() {
            do {
                try appState.dbQueue.write { db -> Void in
                    try entry.delete(db)
                }
                logger.debug("Entry deleted successfully")
            } catch {
                logger.error("Failed to delete entry: \(error.localizedDescription)")
                deleteErrorMessage = error.localizedDescription
                showDeleteError = true
            }
        }

        var body: some SwiftUI.View {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Self.dateFormatter.string(from: entry.date))")
                        .fontDesign(.monospaced)
                        .font(.system(size: 10.0)) // TODO: make customizable
                        .foregroundStyle(.secondary)
                    
                    Text(entry.note)
                        .fontDesign(.rounded)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                Button {
                    let clipboard = NSPasteboard.general
                    // Not quite sure why I need to clear the contents before setting the string
                    clipboard.clearContents()
                    clipboard.setString(entry.note, forType: .string)
                    
                    showCopiedFeedback = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        showCopiedFeedback = false
                    }
                } label: {
                    if showCopiedFeedback {
                        Image(systemName: "checkmark")
                    } else {
                        Image(systemName: "document.on.document")
                    }
                }
                .opacity(lineIsHovered ? 1.0 : 0.0)
                .buttonStyle(.borderless)
                .overlay(alignment: .trailing) {
                    if showCopiedFeedback {
                        Text("Copied")
                            .font(.caption)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.thinMaterial)
                            .cornerRadius(4)
                            .offset(x: -20)
                            .transition(.opacity)
                            .fixedSize()
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: showCopiedFeedback)
                
                Button {
                    deleteEntry()
                } label: {
                    Image(systemName: "trash")
                }
                .opacity(lineIsHovered ? 1.0 : 0.0)
                .buttonStyle(.borderless)
            }
            .onHover { hovered in
                lineIsHovered = hovered
            }
            .alert("Delete Failed", isPresented: $showDeleteError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(deleteErrorMessage)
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
