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
    /// Cached regex pattern for tag extraction to avoid recompilation on every call.
    private static let tagRegex: NSRegularExpression? = {
        let pattern = #"#([^\s#]+)"#
        return try? NSRegularExpression(pattern: pattern)
    }()

    /// Extracts hashtags from note content.
    ///
    /// A tag is defined as: `#` followed by non-whitespace characters.
    /// Tags are automatically trimmed to end with alphanumeric characters or emojis only.
    ///
    /// Examples:
    /// - `#hello` → "hello"
    /// - `#hello-world` → "hello-world"
    /// - `#idea:` → "idea"
    /// - `#bug!` → "bug"
    /// - `#what?` → "what"
    ///
    /// - Parameter text: The note content to extract tags from
    /// - Returns: Array of extracted tag names (without the `#` prefix)
    static func extractTags(from text: String) -> [String] {
        guard let regex = tagRegex else {
            return []
        }

        let nsString = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsString.length))

        return matches.compactMap { match in
            guard match.numberOfRanges > 1 else { return nil }
            let tagRange = match.range(at: 1)
            var rawTag = nsString.substring(with: tagRange)

            // Trim trailing characters until we end with alphanumeric or emoji
            while !rawTag.isEmpty {
                let lastChar = rawTag.last!
                // Check if last character is alphanumeric or emoji
                if lastChar.isLetter || lastChar.isNumber || lastChar.unicodeScalars.contains(where: { $0.properties.isEmoji }) {
                    break
                }
                rawTag.removeLast()
            }

            return rawTag.isEmpty ? nil : rawTag
        }
    }
}
