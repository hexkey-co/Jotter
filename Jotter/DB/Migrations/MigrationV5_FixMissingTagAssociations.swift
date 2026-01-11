import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV5")

/// Migration V5: Fix missing tag associations from entries.
///
/// This migration re-processes all existing entries to create missing EntryTag associations.
/// This is needed because before the Tag.didInsert() fix, tags were created but associations
/// were silently skipped when tag.id was nil.
///
/// **Behavior:**
/// - Extracts tags from each entry's note content
/// - Creates tags if they don't exist
/// - Creates missing EntryTag associations
/// - Skips associations that already exist (idempotent)
///
/// **Data Safety:**
/// - Entry count is validated before/after to ensure no data loss
/// - Only creates associations, never deletes
enum MigrationV5_FixMissingTagAssociations {

    /// Executes the missing tag associations fix migration.
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error or `AppError.saveFailed` if entry count changes
    @Sendable static func migrate(_ db: Database) throws {
        let entryCountBefore = try Entry.fetchCount(db)
        logger.info("Starting tag association fix with \(entryCountBefore) entries")

        let entries = try Entry.fetchAll(db)
        var associationsCreated = 0
        var associationsSkipped = 0

        for entry in entries {
            let stats = try fixEntryTags(db, entry: entry)
            associationsCreated += stats.created
            associationsSkipped += stats.skipped
        }

        // Verify no entry data loss
        let entryCountAfter = try Entry.fetchCount(db)
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during tag association fix! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }

        logger.info("Tag association fix completed: \(associationsCreated) created, \(associationsSkipped) already existed, entries preserved: \(entryCountAfter)")
    }

    /// Fixes tag associations for a single entry.
    ///
    /// Extracts tags from the entry's content and creates missing associations.
    ///
    /// - Parameters:
    ///   - db: The database connection
    ///   - entry: The entry to fix associations for
    /// - Returns: Statistics tuple (created, skipped)
    /// - Throws: Database error if fix fails
    private static func fixEntryTags(_ db: Database, entry: Entry) throws -> (created: Int, skipped: Int) {
        let tagNames = Tag.extractTags(from: entry.note)
        let entryIdString = entry.id.uuidString.uppercased()
        var created = 0
        var skipped = 0

        for tagName in tagNames {
            // Get or create the tag
            let tag = try QueryHelpers.getOrCreateTag(db, name: tagName)

            guard let tagId = tag.id else {
                logger.warning("Tag ID is nil for tag '\(tagName, privacy: .private)', skipping")
                continue
            }

            // Check if association already exists
            let exists = try EntryTag
                .filter(Column("entryId") == entryIdString && Column("tagId") == tagId)
                .fetchCount(db) > 0

            if exists {
                skipped += 1
            } else {
                // Create the missing association
                let entryTag = EntryTag(entryId: entryIdString, tagId: tagId)
                try entryTag.insert(db)
                created += 1
            }
        }

        return (created, skipped)
    }
}
