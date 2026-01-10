import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV2")

enum MigrationV2_CreateTagTables {
    @Sendable static func migrate(_ db: Database) throws {
        let entryCountBefore = try Entry.fetchCount(db)
        logger.info("Starting tag tables migration with \(entryCountBefore) existing entries")

        logger.info("Migrating to schema version 2: Adding tag tables")

        logger.info("Creating 'tag' table")
        try db.create(table: "tag", ifNotExists: true) { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .text).notNull().unique()
        }

        logger.info("Creating 'entryTag' junction table")
        try db.create(table: "entryTag", ifNotExists: true) { table in
            table.column("entryId", .text)
                .notNull()
                .references("entry", column: "id", onDelete: .cascade)
            table.column("tagId", .integer)
                .notNull()
                .references("tag", column: "id", onDelete: .cascade)
            table.primaryKey(["entryId", "tagId"])
        }

        logger.info("Creating indexes for entryTag table")
        try db.create(index: "idx_entryTag_entryId", on: "entryTag", columns: ["entryId"], ifNotExists: true)
        try db.create(index: "idx_entryTag_tagId", on: "entryTag", columns: ["tagId"], ifNotExists: true)

        let entryCountAfter = try Entry.fetchCount(db)
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during migration! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }
        logger.info("Tag tables migration completed successfully, \(entryCountAfter) entries preserved")
        logger.info("Migration to schema version 2 complete")
    }
}
