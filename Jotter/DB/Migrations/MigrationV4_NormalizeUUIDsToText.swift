import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV4")

enum MigrationV4_NormalizeUUIDsToText {
    @Sendable static func migrate(_ db: Database) throws {
        let entryCountBefore = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry") ?? 0
        logger.info("Starting UUID normalization migration with \(entryCountBefore) entries")
        logger.info("Note: Tag tables will be dropped and recreated from notes")
        
        logger.info("Normalizing UUIDs from BLOB to TEXT format")

        let idType = try String.fetchOne(db, sql: "SELECT type FROM pragma_table_info('entry') WHERE name = 'id'")
        logger.info("Current id column type: \(idType ?? "unknown")")

        let blobCount = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry WHERE typeof(id) = 'blob'") ?? 0
        logger.info("Found \(blobCount) entries with BLOB UUIDs")

        if blobCount == 0 && idType?.lowercased() == "text" {
            logger.info("All UUIDs are already TEXT format, skipping migration")
            return
        }

        logger.info("Dropping tag tables (will be recreated from notes)")
        try db.drop(table: "entryTag")
        try db.drop(table: "tag")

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

        let invalidUUIDCount = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry_new WHERE length(id) != 36") ?? 0
        if invalidUUIDCount > 0 {
            logger.error("Found \(invalidUUIDCount) entries with invalid UUID length after conversion")
            throw AppError.saveFailed("UUID conversion produced \(invalidUUIDCount) invalid UUIDs")
        }
        logger.info("All UUIDs converted successfully (length validation passed)")

        logger.info("Replacing old entry table")
        try db.drop(table: "entry")
        try db.rename(table: "entry_new", to: "entry")

        logger.info("Recreating tag tables")
        try db.create(table: "tag") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .text).notNull().unique()
        }

        try db.create(table: "entryTag") { table in
            table.column("entryId", .text)
                .notNull()
                .references("entry", column: "id", onDelete: .cascade)
            table.column("tagId", .integer)
                .notNull()
                .references("tag", column: "id", onDelete: .cascade)
            table.primaryKey(["entryId", "tagId"])
        }

        try db.create(index: "idx_entryTag_entryId", on: "entryTag", columns: ["entryId"])
        try db.create(index: "idx_entryTag_tagId", on: "entryTag", columns: ["tagId"])

        logger.info("Re-indexing tags from all notes")
        let entries = try Entry.fetchAll(db)
        var tagCount = 0
        var associationCount = 0

        for entry in entries {
            let tagNames = Tag.extractTags(from: entry.note)
            for tagName in tagNames {
                let tag: Tag
                if let existingTag = try Tag.filter(Column("name") == tagName).fetchOne(db) {
                    tag = existingTag
                } else {
                    let newTag = Tag(id: nil, name: tagName)
                    try newTag.insert(db)
                    tag = newTag
                    tagCount += 1
                }
                
                guard let tagId = tag.id else { continue }
                // Always use uppercase UUIDs for consistency
                let entryTag = EntryTag(entryId: entry.id.uuidString.uppercased(), tagId: tagId)
                try entryTag.insert(db)
                associationCount += 1
            }
        }
        
        let entryCountAfter = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry") ?? 0
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during UUID normalization! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }

        logger.info("UUID normalization complete: created \(tagCount) tags and \(associationCount) associations. \(entryCountAfter) entries preserved.")
    }
}
