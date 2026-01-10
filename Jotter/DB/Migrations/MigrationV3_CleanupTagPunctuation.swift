import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV3")

/// Migration V3: Clean up trailing punctuation from existing tags.
///
/// This migration normalizes tag names by removing trailing punctuation characters.
/// For example: `#idea:` becomes `idea`, `#bug!` becomes `bug`.
///
/// **Behavior:**
/// - Tags ending with letters, numbers, or emojis are unchanged
/// - Tags with duplicate cleaned names are merged (associations combined)
/// - Empty tags after cleaning are skipped
///
/// **Data Safety:**
/// - Entry count is validated before/after to ensure no data loss
/// - Tag associations are preserved during merges
enum MigrationV3_CleanupTagPunctuation {

    /// Executes the tag punctuation cleanup migration.
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error or `AppError.saveFailed` if entry count changes
    @Sendable static func migrate(_ db: Database) throws {
        let tagCountBefore = try Tag.fetchCount(db)
        let entryCountBefore = try Entry.fetchCount(db)
        logger.info("Starting tag cleanup with \(tagCountBefore) tags and \(entryCountBefore) entries")

        let tags = try Tag.fetchAll(db)

        for tag in tags {
            try cleanupTag(db, tag: tag)
        }

        // Verify no entry data loss
        let entryCountAfter = try Entry.fetchCount(db)
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during tag cleanup! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }

        let tagCountAfter = try Tag.fetchCount(db)
        logger.info("Tag cleanup completed, entries preserved: \(entryCountAfter), tags: \(tagCountBefore) → \(tagCountAfter)")
    }

    /// Cleans up a single tag by removing trailing punctuation.
    ///
    /// If another tag with the cleaned name exists, merges the tags by:
    /// 1. Reassigning all entry associations to the cleaned tag
    /// 2. Deleting the old tag (cascade removes old associations)
    ///
    /// - Parameters:
    ///   - db: The database connection
    ///   - tag: The tag to clean up
    /// - Throws: Database error if cleanup fails
    private static func cleanupTag(_ db: Database, tag: Tag) throws {
        let cleanedName = Tag.cleanTrailingPunctuation(from: tag.name)

        // Skip if unchanged or empty after cleaning
        guard !cleanedName.isEmpty && cleanedName != tag.name else { return }

        if let existingTag = try Tag.filter(Column("name") == cleanedName).fetchOne(db) {
            // Merge: move all associations to the existing cleaned tag
            try mergeTag(db, from: tag, into: existingTag)
        } else {
            // Simple rename
            logger.info("Renaming tag '\(tag.name, privacy: .private)' to '\(cleanedName, privacy: .private)'")
            try db.execute(sql: "UPDATE tag SET name = ? WHERE id = ?", arguments: [cleanedName, tag.id])
        }
    }

    /// Merges one tag into another by reassigning all entry associations.
    ///
    /// - Parameters:
    ///   - db: The database connection
    ///   - from: The tag to merge from (will be deleted)
    ///   - into: The tag to merge into (will receive all associations)
    /// - Throws: Database error if merge fails
    private static func mergeTag(_ db: Database, from oldTag: Tag, into newTag: Tag) throws {
        logger.info("Merging tag '\(oldTag.name, privacy: .private)' into existing '\(newTag.name, privacy: .private)'")

        guard let oldTagId = oldTag.id, let newTagId = newTag.id else { return }

        let entryTags = try EntryTag.filter(Column("tagId") == oldTagId).fetchAll(db)

        for entryTag in entryTags {
            let newEntryTag = EntryTag(entryId: entryTag.entryId, tagId: newTagId)
            do {
                try newEntryTag.insert(db)
            } catch {
                // Ignore UNIQUE constraint violations (association already exists)
                if !error.localizedDescription.contains("UNIQUE constraint") {
                    logger.warning("Unexpected error creating entry-tag association during migration: \(error.localizedDescription, privacy: .private)")
                }
            }
        }

        // Delete old tag (cascade removes old associations)
        try oldTag.delete(db)
    }
}
