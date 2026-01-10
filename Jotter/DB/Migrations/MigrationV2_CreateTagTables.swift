import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV2")

/// Migration V2: Add tag support to the database.
///
/// This migration adds two new tables:
/// - `tag`: Stores unique tag names
/// - `entryTag`: Junction table linking entries to tags
///
/// **Schema Changes:**
/// - Creates tag table with auto-incremented ID and unique name
/// - Creates entryTag junction table with composite primary key
/// - Adds indexes for efficient tag queries
///
/// **Data Safety:**
/// - Existing entries are preserved (validates count before/after)
/// - Uses `ifNotExists` to make migration idempotent
enum MigrationV2_CreateTagTables {

    /// Executes the migration to add tag tables.
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error or `AppError.saveFailed` if entry count changes
    @Sendable static func migrate(_ db: Database) throws {
        let entryCountBefore = try Entry.fetchCount(db)
        logger.info("Starting tag tables migration with \(entryCountBefore) existing entries")

        try TableSchemas.createTagTable(db)
        try TableSchemas.createEntryTagTable(db)
        try TableSchemas.createEntryTagIndexes(db)

        // Verify no data loss occurred
        let entryCountAfter = try Entry.fetchCount(db)
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during migration! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }

        logger.info("Tag tables migration completed successfully, \(entryCountAfter) entries preserved")
    }
}
