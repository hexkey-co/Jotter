import Foundation
import GRDB

/// Helper functions for building database queries.
///
/// This enum extracts common query-building logic to avoid duplication
/// across different query methods.
enum QueryHelpers {

    /// Applies tag search filter to an entry query.
    ///
    /// Keeps entries that have at least one tag matching `tagNameHasPrefix`.
    ///
    /// - Parameters:
    ///   - query: The base query to filter
    ///   - search: The tag search string (may include `#` prefix)
    /// - Returns: Modified query with tag filter applied
    static func applyTagFilter(
        _ query: QueryInterfaceRequest<Entry>,
        search: String
    ) -> QueryInterfaceRequest<Entry> {
        return query
            .joining(required: Entry.tags.filter(tagNameHasPrefix(search)))
            .distinct()
    }

    /// Matches tags whose name starts with the search text, ignoring case and any `#`.
    ///
    /// `%` and `_` are LIKE wildcards but also valid in tags, so they are escaped.
    static func tagNameHasPrefix(_ search: String) -> SQLExpression {
        var pattern = search.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "#", with: "")
        for special in ["\\", "%", "_"] {
            pattern = pattern.replacingOccurrences(of: special, with: "\\" + special)
        }
        return Column("name").like(pattern + "%", escape: "\\")
    }

    /// Applies date range filter to an entry query.
    ///
    /// Filters entries by date column using the provided date range.
    /// If filter type is `.allTime`, no filter is applied.
    ///
    /// - Parameters:
    ///   - query: The base query to filter
    ///   - filter: The history filter containing date range
    /// - Returns: Modified query with date filter applied (or original if allTime)
    static func applyDateFilter(
        _ query: QueryInterfaceRequest<Entry>,
        filter: HistoryFilter
    ) -> QueryInterfaceRequest<Entry> {
        guard filter.type != .allTime else { return query }
        return query.filter(Column("date") >= filter.fromDate && Column("date") <= filter.toDate)
    }

    /// Builds a complete history query with filtering and pagination.
    ///
    /// Combines:
    /// - Descending date ordering
    /// - Optional tag search filter
    /// - Optional date range filter
    /// - Pagination (limit + offset)
    ///
    /// - Parameters:
    ///   - filter: History filter with tag search and date range
    ///   - pagination: Pagination state with page size and current page
    /// - Returns: Fully configured query ready for execution
    static func buildHistoryQuery(
        filter: HistoryFilter,
        pagination: PaginationState
    ) -> QueryInterfaceRequest<Entry> {
        var query = Entry.order(Column("date").desc)

        if !filter.tagSearch.isEmpty {
            query = applyTagFilter(query, search: filter.tagSearch)
        }

        query = applyDateFilter(query, filter: filter)

        let offset = pagination.currentPage * pagination.pageSize
        query = query.limit(pagination.pageSize, offset: offset)

        return query
    }

    /// Gets an existing tag or creates a new one atomically.
    ///
    /// This method:
    /// 1. Searches for existing tag by name (case-sensitive)
    /// 2. If found, returns the existing tag
    /// 3. If not found, inserts new tag and returns it with auto-generated ID
    ///
    /// - Parameters:
    ///   - db: The database connection (must be within a write transaction)
    ///   - name: The tag name to find or create
    /// - Returns: The existing or newly created tag with ID populated
    /// - Throws: Database error if query or insertion fails
    static func getOrCreateTag(_ db: Database, name: String) throws -> Tag {
        if let existingTag = try Tag.filter(Column("name") == name).fetchOne(db) {
            return existingTag
        } else {
            let newTag = Tag(id: nil, name: name)
            return try newTag.inserted(db)
        }
    }
}
