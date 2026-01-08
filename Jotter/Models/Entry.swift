//
//  Entry.swift
//  Jotter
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

        // Try to decode UUID, with fallback and warning for corrupted data
        if let uuidString = try? container.decode(String.self, forKey: .id) {
            if let uuid = UUID(uuidString: uuidString) {
                self.id = uuid
            } else {
                // Log warning about corrupted UUID data
                logger.warning("Corrupted UUID string in database: '\(uuidString, privacy: .private)'. Generating new UUID.")
                self.id = UUID()
            }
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
}

extension Entry {
    static func mock() -> Entry {
        return Entry(note: "this is a\nmultiline mock")
    }
}
