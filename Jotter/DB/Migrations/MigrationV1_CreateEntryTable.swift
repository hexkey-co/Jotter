import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV1")

enum MigrationV1_CreateEntryTable {
    @Sendable static func migrate(_ db: Database) throws {
        logger.info("Creating 'entry' table")
        try db.create(table: "entry", ifNotExists: true) { table in
            table.column("id", .text).primaryKey()
            table.column("date", .datetime).notNull()
            table.column("note", .text).notNull()
        }
        let count = try Entry.fetchCount(db)
        logger.info("Entry table has \(count) records after migration")
    }
}
