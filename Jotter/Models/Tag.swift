//
//  Tag.swift
//  Jotter
//
//  Created by José Duarte on 06/01/2025.
//

import Foundation
import GRDB

struct Tag: Identifiable, Hashable, Codable, FetchableRecord, PersistableRecord {
    var id: Int64?
    let name: String

    static let entries = hasMany(Entry.self, through: hasMany(EntryTag.self), using: EntryTag.entry)
}

struct EntryTag: Codable, FetchableRecord, PersistableRecord {
    let entryId: String  // UUID as String
    let tagId: Int64

    static let entry = belongsTo(Entry.self)
    static let tag = belongsTo(Tag.self)
}

extension Tag {
    /// Extracts tags from note content.
    /// A tag is defined as: # followed by non-whitespace characters (letters, numbers, hyphens, underscores, etc.)
    /// Trailing punctuation (:,.;-_) is stripped from the tag name.
    /// Examples: #hello #hello-world #123 #test_tag #idea: -> "idea"
    static func extractTags(from text: String) -> [String] {
        let pattern = #"#([^\s#]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }

        let nsString = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsString.length))

        return matches.compactMap { match in
            guard match.numberOfRanges > 1 else { return nil }
            let tagRange = match.range(at: 1)
            let rawTag = nsString.substring(with: tagRange)
            // Strip trailing punctuation
            return rawTag.trimmingCharacters(in: CharacterSet(charactersIn: ":,.;-_"))
        }
    }
}
