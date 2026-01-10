import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV4")

/// Migration V4: Normalize all UUIDs to TEXT format and uppercase.
///
/// This migration handles early database versions that stored UUIDs as BLOB.
/// It also normalizes all UUIDs to uppercase for consistency.
///
/// **Process:**
/// 1. Check if migration is needed (BLOB UUIDs exist or not all TEXT)
/// 2. Drop tag tables (will be recreated from notes)
/// 3. Create new entry table with TEXT id column
/// 4. Copy entries, converting BLOB → TEXT and uppercasing all UUIDs
/// 5. Replace old entry table
/// 6. Recreate tag tables with TableSchemas
/// 7. Re-index all tags from note content
///
/// **Data Safety:**
/// - Entry count validated before/after
/// - UUID length validated (must be 36 characters)
/// - All UUIDs normalized to uppercase
enum MigrationV4_NormalizeUUIDsToText {

    /// Executes the UUID normalization migration.
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error or `AppError.saveFailed` if validation fails
    @Sendable static func migrate(_ db: Database) throws {
        let entryCountBefore = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry") ?? 0
        logger.info("Starting UUID normalization migration with \(entryCountBefore) entries")
        logger.info("Note: Tag tables will be dropped and recreated from notes")

        // Check if migration is actually needed
        guard try migrationNeeded(db) else {
            logger.info("All UUIDs are already TEXT format, skipping migration")
            return
        }

        // Drop tag tables - will be recreated after UUID conversion
        logger.info("Dropping tag tables (will be recreated from notes)")
        try db.drop(table: "entryTag")
        try db.drop(table: "tag")

        // Convert UUIDs from BLOB to TEXT and uppercase all
        try convertUUIDsToText(db)

        // Recreate tag schema using shared definitions
        try recreateTagSchema(db)

        // Re-index all tags from notes
        let (tagCount, associationCount) = try reindexTags(db)

        // Verify no entry data loss
        let entryCountAfter = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry") ?? 0
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during UUID normalization! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }

        logger.info("UUID normalization complete: created \(tagCount) tags and \(associationCount) associations. \(entryCountAfter) entries preserved.")
    }

    /// Checks if UUID normalization migration is needed.
    ///
    /// Migration is needed if:
    /// - Any UUIDs are stored as BLOB type
    /// - ID column type is not TEXT
    ///
    /// - Parameter db: The database connection
    /// - Returns: True if migration is needed
    /// - Throws: Database error if query fails
    private static func migrationNeeded(_ db: Database) throws -> Bool {
        let idType = try String.fetchOne(db, sql: "SELECT type FROM pragma_table_info('entry') WHERE name = 'id'")
        logger.info("Current id column type: \(idType ?? "unknown")")

        let blobCount = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry WHERE typeof(id) = 'blob'") ?? 0
        logger.info("Found \(blobCount) entries with BLOB UUIDs")

        return blobCount > 0 || idType?.lowercased() != "text"
    }

    /// Converts UUIDs from BLOB to TEXT format and uppercases all UUIDs.
    ///
    /// Creates a new entry table, copies all data with UUID conversion,
    /// then replaces the old table.
    ///
    /// **UUID Conversion:**
    /// - BLOB UUIDs: Converted to hyphenated hex string and uppercased
    /// - TEXT UUIDs: Uppercased for consistency
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error or `AppError.saveFailed` if UUID validation fails
    private static func convertUUIDsToText(_ db: Database) throws {
        logger.info("Creating entry_new table with TEXT id column")
        try db.create(table: "entry_new") { table in
            table.column("id", .text).primaryKey()
            table.column("date", .datetime).notNull()
            table.column("note", .text).notNull()
        }

        logger.info("Copying entries and converting UUIDs")
        // IMPORTANT: All UUIDs are normalized to uppercase for consistency
        // - BLOB UUIDs are converted to TEXT and uppercased
        // - Existing TEXT UUIDs are uppercased (defensive normalization)
        try db.execute(sql: """
            INSERT INTO entry_new (id, date, note)
            SELECT
                CASE
                    WHEN typeof(id) = 'blob' THEN upper(
                        hex(substr(id, 1, 4)) || '-' ||
                        hex(substr(id, 5, 2)) || '-' ||
                        hex(substr(id, 7, 2)) || '-' ||
                        hex(substr(id, 9, 2)) || '-' ||
                        hex(substr(id, 11, 6))
                    )
                    ELSE upper(id)
                END as id,
                date,
                note
            FROM entry
            ORDER BY date
            """)

        // Validate UUID conversion
        let invalidUUIDCount = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry_new WHERE length(id) != 36") ?? 0
        if invalidUUIDCount > 0 {
            logger.error("Found \(invalidUUIDCount) entries with invalid UUID length after conversion")
            throw AppError.saveFailed("UUID conversion produced \(invalidUUIDCount) invalid UUIDs")
        }
        logger.info("All UUIDs converted successfully (length validation passed)")

        // Replace old table with new one
        logger.info("Replacing old entry table")
        try db.drop(table: "entry")
        try db.rename(table: "entry_new", to: "entry")
    }

    /// Recreates tag tables using shared schema definitions.
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error if table creation fails
    private static func recreateTagSchema(_ db: Database) throws {
        logger.info("Recreating tag tables")
        try TableSchemas.createTagTable(db)
        try TableSchemas.createEntryTagTable(db)
        try TableSchemas.createEntryTagIndexes(db)
    }

    /// Re-indexes all tags by extracting them from note content.
    ///
    /// Iterates through all entries, extracts hashtags, and creates:
    /// - Tag records (if they don't exist)
    /// - Entry-tag associations
    ///
    /// - Parameter db: The database connection
    /// - Returns: Tuple of (number of unique tags, number of associations created)
    /// - Throws: Database error if indexing fails
    private static func reindexTags(_ db: Database) throws -> (tagCount: Int, associationCount: Int) {
        logger.info("Re-indexing tags from all notes")
        let entries = try Entry.fetchAll(db)
        var uniqueTags = Set<String>()
        var associationCount = 0

        for entry in entries {
            let tagNames = Tag.extractTags(from: entry.note)
            for tagName in tagNames {
                let tag = try QueryHelpers.getOrCreateTag(db, name: tagName)
                uniqueTags.insert(tagName)

                guard let tagId = tag.id else { continue }

                // Always use uppercase UUIDs for consistency
                let entryTag = EntryTag(entryId: entry.id.uuidString.uppercased(), tagId: tagId)
                try entryTag.insert(db)
                associationCount += 1
            }
        }

        return (uniqueTags.count, associationCount)
    }
}
