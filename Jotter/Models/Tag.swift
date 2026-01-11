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

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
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

    /// Removes trailing non-alphanumeric characters from a string.
    ///
    /// This method trims characters from the end of the string until it ends with:
    /// - A letter (isLetter)
    /// - A number (isNumber)
    /// - An emoji (via unicodeScalars.isEmoji check)
    ///
    /// Examples:
    /// - `"hello"` → `"hello"` (unchanged)
    /// - `"idea:"` → `"idea"`
    /// - `"bug!"` → `"bug"`
    /// - `"what?"` → `"what"`
    /// - `"punctuation..."` → `"punctuation"`
    ///
    /// - Parameter string: The string to clean
    /// - Returns: String with trailing punctuation removed, or empty if all characters were removed
    static func cleanTrailingPunctuation(from string: String) -> String {
        var cleaned = string
        while !cleaned.isEmpty {
            let lastChar = cleaned.last!
            if lastChar.isLetter || lastChar.isNumber ||
               lastChar.unicodeScalars.contains(where: { $0.properties.isEmoji }) {
                break
            }
            cleaned.removeLast()
        }
        return cleaned
    }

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
            let rawTag = nsString.substring(with: tagRange)
            let cleaned = cleanTrailingPunctuation(from: rawTag)
            return cleaned.isEmpty ? nil : cleaned
        }
    }
}
