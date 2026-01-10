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

/// A note entry with content, timestamp, and optional tags.
///
/// This is the primary data model for the Jotter app, persisted in SQLite via GRDB.
/// Each entry has a unique UUID identifier and can be associated with multiple tags
/// through the `EntryTag` junction table.
struct Entry:
        Identifiable,
        Hashable,
        Codable,
        FetchableRecord,
        PersistableRecord,
        TableRecord
{
    let id: UUID

    let note: String
    let date: Date

    static let tags = hasMany(Tag.self, through: hasMany(EntryTag.self), using: EntryTag.tag)

    init(id: UUID = .init(), note: String, date: Date = .init()) {
        self.id = id
        self.note = note
        self.date = date
    }

    // MARK: - Codable
    enum CodingKeys: String, CodingKey {
        case id, note, date
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        // Decode UUID with strict validation
        if let uuidString = try? container.decode(String.self, forKey: .id) {
            logger.debug("Decoded UUID string: '\(uuidString, privacy: .public)' (length: \(uuidString.count))")
            guard let uuid = UUID(uuidString: uuidString) else {
                logger.error("Corrupted UUID string in database: '\(uuidString, privacy: .public)'")
                logger.error("UUID string bytes: \(Array(uuidString.utf8), privacy: .public)")
                throw DecodingError.dataCorruptedError(
                    forKey: .id,
                    in: container,
                    debugDescription: "Invalid UUID string: '\(uuidString)'"
                )
            }
            self.id = uuid
        } else {
            self.id = try container.decode(UUID.self, forKey: .id)
        }

        self.note = try container.decode(String.self, forKey: .note)
        self.date = try container.decode(Date.self, forKey: .date)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        // Always store UUIDs as uppercase for consistency
        try container.encode(id.uuidString.uppercased(), forKey: .id)
        try container.encode(note, forKey: .note)
        try container.encode(date, forKey: .date)
    }
}

extension Entry {
    static func mock() -> Entry {
        return Entry(note: "this is a\nmultiline mock")
    }
}
