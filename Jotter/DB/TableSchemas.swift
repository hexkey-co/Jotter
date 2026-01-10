import GRDB

/// Centralized database table schema definitions.
///
/// This enum provides a single source of truth for table schemas,
/// ensuring consistency across migrations and preventing duplication.
enum TableSchemas {

    /// Creates the tag table with auto-incremented primary key and unique name constraint.
    ///
    /// Schema:
    /// - `id`: Auto-incremented integer primary key
    /// - `name`: Unique text column for tag names
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error if table creation fails
    static func createTagTable(_ db: Database) throws {
        try db.create(table: "tag", ifNotExists: true) { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .text).notNull().unique()
        }
    }

    /// Creates the entryTag junction table linking entries to tags.
    ///
    /// Schema:
    /// - `entryId`: Text column (UUID), foreign key to entry.id with cascade delete
    /// - `tagId`: Integer, foreign key to tag.id with cascade delete
    /// - Primary key: composite (entryId, tagId)
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error if table creation fails
    static func createEntryTagTable(_ db: Database) throws {
        try db.create(table: "entryTag", ifNotExists: true) { table in
            table.column("entryId", .text)
                .notNull()
                .references("entry", column: "id", onDelete: .cascade)
            table.column("tagId", .integer)
                .notNull()
                .references("tag", column: "id", onDelete: .cascade)
            table.primaryKey(["entryId", "tagId"])
        }
    }

    /// Creates indexes on the entryTag table for efficient querying.
    ///
    /// Indexes:
    /// - `idx_entryTag_entryId`: Index on entryId for entry→tags lookups
    /// - `idx_entryTag_tagId`: Index on tagId for tag→entries lookups
    ///
    /// - Parameter db: The database connection
    /// - Throws: Database error if index creation fails
    static func createEntryTagIndexes(_ db: Database) throws {
        try db.create(index: "idx_entryTag_entryId", on: "entryTag", columns: ["entryId"], ifNotExists: true)
        try db.create(index: "idx_entryTag_tagId", on: "entryTag", columns: ["tagId"], ifNotExists: true)
    }
}
