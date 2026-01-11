import Foundation
import GRDB
import OSLog
import Combine
import SwiftUI

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "Queries")

/// Database query interface for the Jotter application.
///
/// This enum provides all CRUD operations and complex queries for the application.
/// All methods accept a `DatabaseQueue` parameter for dependency injection and testability.
///
/// **UUID Consistency Convention:**
/// All UUIDs are stored and handled as UPPERCASE strings throughout the application:
/// - New UUIDs are created with `.uuidString.uppercased()`
/// - Migration V4 normalizes all existing UUIDs to uppercase
/// - This ensures consistent behavior across all database operations
enum Queries {

    // MARK: - Write Operations

    /// Deletes an entry from the database.
    ///
    /// This operation cascades to remove all associated tag relationships
    /// due to foreign key constraints on the entryTag table.
    ///
    /// - Parameters:
    ///   - entry: The entry to delete
    ///   - dbQueue: The database queue to execute against
    /// - Throws: Database error if deletion fails
    static func deleteEntry(_ entry: Entry, in dbQueue: DatabaseQueue) throws {
        _ = try dbQueue.write { db in
            try entry.delete(db)
        }
    }

    /// Saves a new note entry with extracted tags.
    ///
    /// This method performs the following operations atomically:
    /// 1. Inserts the entry with a new UUID
    /// 2. Extracts hashtags from the note content using `Tag.extractTags()`
    /// 3. For each tag:
    ///    - Gets existing tag or creates new one
    ///    - Creates entry-tag association
    ///
    /// Empty content is ignored (early return).
    ///
    /// - Parameters:
    ///   - content: The note content to save
    ///   - dbQueue: The database queue to execute against
    /// - Throws: Database error if save operation fails
    static func saveNote(content: String, in dbQueue: DatabaseQueue) throws {
        guard !content.isEmpty else { return }

        let entry = Entry(note: content)
        let tagNames = Tag.extractTags(from: content)

        try dbQueue.write { db in
            try entry.insert(db)
            try associateTags(db, entry: entry, tagNames: tagNames)
        }
    }

    /// Associates tags with an entry, creating tags if they don't exist.
    ///
    /// - Parameters:
    ///   - db: The database connection (must be in write transaction)
    ///   - entry: The entry to associate tags with
    ///   - tagNames: Array of tag names to associate
    /// - Throws: Database error if association fails
    private static func associateTags(_ db: Database, entry: Entry, tagNames: [String]) throws {
        let entryIdString = entry.id.uuidString.uppercased()

        for tagName in tagNames {
            let tag = try QueryHelpers.getOrCreateTag(db, name: tagName)

            guard let tagId = tag.id else {
                logger.error("Tag ID unexpectedly nil for tag: \(tagName, privacy: .private)")
                continue
            }

            let entryTag = EntryTag(entryId: entryIdString, tagId: tagId)
            try entryTag.insert(db)
        }
    }

    // MARK: - Read Operations

    /// Fetches the total number of pages for a given filter and page size.
    ///
    /// Page calculation: `max(1, (count + pageSize - 1) / pageSize)`
    /// This ensures at least 1 page is returned even for empty results.
    ///
    /// - Parameters:
    ///   - filter: History filter with tag search and date range
    ///   - pageSize: Number of entries per page
    ///   - dbQueue: The database queue to execute against
    /// - Returns: Total number of pages (minimum 1)
    /// - Throws: Database error if query fails
    static func fetchTotalPages(
        filter: HistoryFilter,
        pageSize: Int,
        in dbQueue: DatabaseQueue
    ) async throws -> Int {
        let count = try await dbQueue.read { db in
            var query = Entry.all()

            if !filter.tagSearch.isEmpty {
                query = QueryHelpers.applyTagFilter(query, search: filter.tagSearch)
            }

            query = QueryHelpers.applyDateFilter(query, filter: filter)

            return try query.fetchCount(db)
        }
        return max(1, (count + pageSize - 1) / pageSize)
    }

    /// Fetches a page of history entries with filtering.
    ///
    /// Entries are ordered by date descending (newest first) and support:
    /// - Tag search (case-insensitive prefix match)
    /// - Date range filtering
    /// - Pagination (page size + offset)
    ///
    /// - Parameters:
    ///   - filter: History filter with tag search and date range
    ///   - pagination: Pagination state with page size and current page
    ///   - dbQueue: The database queue to execute against
    /// - Returns: Array of entries for the requested page
    /// - Throws: Database error if query fails
    static func fetchHistory(
        filter: HistoryFilter,
        pagination: PaginationState,
        in dbQueue: DatabaseQueue
    ) throws -> [Entry] {
        try dbQueue.read { db in
            let query = QueryHelpers.buildHistoryQuery(filter: filter, pagination: pagination)
            return try query.fetchAll(db)
        }
    }

    /// Creates a GRDB ValueObservation for history entries.
    ///
    /// This observation automatically triggers updates when:
    /// - Entries are added, modified, or deleted
    /// - Tags are added, modified, or deleted (if using tag filter)
    /// - Any associated data changes that affects the query result
    ///
    /// **Important:** Filter and pagination values are captured at observation creation time.
    /// To update filters, cancel the observation and create a new one.
    ///
    /// - Parameters:
    ///   - filter: History filter with tag search and date range (captured at creation)
    ///   - pagination: Pagination state (captured at creation)
    /// - Returns: ValueObservation that emits entry arrays when data changes
    static func historyObservation(
        filter: HistoryFilter,
        pagination: PaginationState
    ) -> ValueObservation<ValueReducers.Fetch<[Entry]>> {
        return ValueObservation.tracking { db in
            let query = QueryHelpers.buildHistoryQuery(filter: filter, pagination: pagination)
            return try query.fetchAll(db)
        }
    }

    /// Fetches the most recent entries for quick recall.
    ///
    /// - Parameters:
    ///   - limit: Maximum number of entries to return
    ///   - dbQueue: The database queue to execute against
    /// - Returns: Array of most recent entries, ordered by date descending
    /// - Throws: Database error if query fails
    static func fetchQuickRecallNotes(limit: Int, in dbQueue: DatabaseQueue) async throws -> [Entry] {
        try await dbQueue.read { db in
            try Entry.order(Column("date").desc)
                .limit(limit)
                .fetchAll(db)
        }
    }

    /// Fetches all entries with optional date range filtering.
    ///
    /// Used primarily for export operations where all matching entries are needed.
    ///
    /// - Parameters:
    ///   - dateRange: Optional date range filter (from, to). If nil, returns all entries.
    ///   - dbQueue: The database queue to execute against
    /// - Returns: Array of all matching entries, ordered by date descending
    /// - Throws: Database error if query fails
    static func fetchAllEntries(dateRange: (from: Date, to: Date)?, in dbQueue: DatabaseQueue) throws -> [Entry] {
        try dbQueue.read { db in
            var query = Entry.order(Column("date").desc)
            if let range = dateRange {
                query = query.filter(Column("date") >= range.from && Column("date") <= range.to)
            }
            return try query.fetchAll(db)
        }
    }

    /// Searches for tags matching a prefix (case-insensitive).
    ///
    /// Returns up to `limit` tags whose names start with the search prefix.
    /// The `#` prefix is automatically stripped from the search string.
    ///
    /// - Parameters:
    ///   - prefix: The search prefix (may include `#` which will be removed)
    ///   - limit: Maximum number of results to return (default: 10)
    ///   - dbQueue: The database queue to execute against
    /// - Returns: Array of tag names matching the prefix, ordered alphabetically
    /// - Throws: Database error if query fails
    static func searchTags(prefix: String, limit: Int = 10, in dbQueue: DatabaseQueue) async throws -> [String] {
        let searchPrefix = prefix.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "#", with: "")

        guard !searchPrefix.isEmpty else {
            return []
        }

        return try await dbQueue.read { db in
            try Tag
                .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [searchPrefix])
                .order(Column("name"))
                .limit(limit)
                .fetchAll(db)
                .map { $0.name }
        }
    }
}
