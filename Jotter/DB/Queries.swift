import Foundation
import GRDB
import OSLog
import Combine
import SwiftUI

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "Queries")

/// Database query interface for the Jotter application.
///
/// IMPORTANT: UUID Consistency Convention
/// All UUIDs are stored and handled as UPPERCASE strings throughout the application:
/// - New UUIDs are created with `.uuidString.uppercased()`
/// - Migration V4 normalizes all existing UUIDs to uppercase
/// - This ensures consistent behavior across all database operations
enum Queries {
    
    static func deleteEntry(_ entry: Entry, in dbQueue: DatabaseQueue) throws {
        _ = try dbQueue.write { db in
            try entry.delete(db)
        }
        logger.debug("Entry deleted successfully: \(entry.id.uuidString.uppercased(), privacy: .private)")
    }

    static func saveNote(content: String, in dbQueue: DatabaseQueue) throws {
        if content.isEmpty { return }
        
        let entry = Entry(note: content)
        let tagNames = Tag.extractTags(from: content)

        try dbQueue.write { db in
            try entry.insert(db)
            let entryIdString = entry.id.uuidString.uppercased()
            logger.debug("Inserted entry with ID: \(entryIdString, privacy: .private)")

            let entryExists = try Entry.fetchOne(db, key: entryIdString) != nil
            logger.debug("Entry exists in database: \(entryExists)")

            for tagName in tagNames {
                let tag: Tag
                if let existingTag = try Tag.filter(Column("name") == tagName).fetchOne(db) {
                    tag = existingTag
                } else {
                    let newTag = Tag(id: nil, name: tagName)
                    try newTag.insert(db)
                    tag = newTag
                }

                guard let tagId = tag.id else {
                    logger.error("Tag ID unexpectedly nil for tag: \(tagName, privacy: .private)")
                    continue
                }
                logger.debug("Creating entry-tag association: entryId=\(entryIdString, privacy: .private), tagId=\(tagId, privacy: .private)")
                // Always use uppercase UUIDs for consistency
                let entryTag = EntryTag(entryId: entryIdString, tagId: tagId)
                try entryTag.insert(db)
            }
        }
        logger.debug("Note saved successfully with \(tagNames.count) tag(s)")
    }

    static func fetchTotalPages(
        filter: HistoryFilter,
        pageSize: Int,
        in dbQueue: DatabaseQueue
    ) async throws -> Int {
        let count = try await dbQueue.read { db in
            var query = Entry.all()
            if filter.type != .allTime {
                query = query.filter(Column("date") >= filter.fromDate && Column("date") <= filter.toDate)
            }
            if !filter.tagSearch.isEmpty {
                 let searchTag = filter.tagSearch.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "#", with: "")
                let tagAlias = TableAlias()
                query = query
                    .joining(required: Entry.tags
                        .aliased(tagAlias)
                        .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [searchTag]))
            }
            return try query.fetchCount(db)
        }
        return max(1, (count + pageSize - 1) / pageSize)
    }

    static func fetchHistory(
        filter: HistoryFilter,
        pagination: PaginationState,
        in dbQueue: DatabaseQueue
    ) throws -> [Entry] {
        try dbQueue.read { db in
            var query = Entry.order(Column("date").desc)

            if !filter.tagSearch.isEmpty {
                let searchTag = filter.tagSearch.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "#", with: "")
                let tagAlias = TableAlias()
                query = query
                    .joining(required: Entry.tags
                        .aliased(tagAlias)
                        .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [searchTag]))
            }

            if filter.type != .allTime {
                query = query.filter(Column("date") >= filter.fromDate && Column("date") <= filter.toDate)
            }

            let offset = pagination.currentPage * pagination.pageSize
            query = query.limit(pagination.pageSize, offset: offset)
            return try query.fetchAll(db)
        }
    }

    static func historyObservation(
        filter: HistoryFilter,
        pagination: PaginationState
    ) -> ValueObservation<ValueReducers.Fetch<[Entry]>> {
        return ValueObservation.tracking { db in
            var query = Entry.order(Column("date").desc)

            if !filter.tagSearch.isEmpty {
                let searchTag = filter.tagSearch.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "#", with: "")
                let tagAlias = TableAlias()
                query = query
                    .joining(required: Entry.tags
                        .aliased(tagAlias)
                        .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [searchTag]))
            }

            if filter.type != .allTime {
                query = query.filter(Column("date") >= filter.fromDate && Column("date") <= filter.toDate)
            }

            let offset = pagination.currentPage * pagination.pageSize
            query = query.limit(pagination.pageSize, offset: offset)
            let results = try query.fetchAll(db)
            logger.debug("[observeHistory] Query returned \(results.count) entries")
            return results
        }
    }
    
    static func fetchQuickRecallNotes(limit: Int, in dbQueue: DatabaseQueue) async throws -> [Entry] {
        try await dbQueue.read { db in
            try Entry.order(Column("date").desc)
                .limit(limit)
                .fetchAll(db)
        }
    }

    static func fetchAllEntries(dateRange: (from: Date, to: Date)?, in dbQueue: DatabaseQueue) throws -> [Entry] {
        try dbQueue.read { db in
            var query = Entry.order(Column("date").desc)
            if let range = dateRange {
                query = query.filter(Column("date") >= range.from && Column("date") <= range.to)
            }
            return try query.fetchAll(db)
        }
    }
}
