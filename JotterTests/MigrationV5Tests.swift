//
//  MigrationV5Tests.swift
//  JotterTests
//
//  Created by Claude Code on 11/01/2025.
//

import XCTest
import GRDB
@testable import Jotter

final class MigrationV5Tests: XCTestCase {
    var dbQueue: DatabaseQueue!

    override func setUp() {
        super.setUp()
        // Create an in-memory database for testing
        dbQueue = try! DatabaseQueue()

        // Set up the schema up to V4 (before V5)
        try! dbQueue.write { db in
            // Create entry table (V1)
            try db.create(table: "entry") {
                $0.column("id", .text).primaryKey()
                $0.column("date", .datetime).notNull()
                $0.column("note", .text).notNull()
            }

            // Create tag tables (V2)
            try db.create(table: "tag") {
                $0.column("id", .integer).primaryKey(autoincrement: true)
                $0.column("name", .text).notNull().unique()
            }

            try db.create(table: "entryTag") {
                $0.column("entryId", .text).notNull()
                $0.column("tagId", .integer).notNull()
                $0.primaryKey(["entryId", "tagId"])
                $0.foreignKey(["entryId"], references: "entry", columns: ["id"], onDelete: .cascade)
                $0.foreignKey(["tagId"], references: "tag", columns: ["id"], onDelete: .cascade)
            }

            try db.create(index: "idx_entryTag_entryId", on: "entryTag", columns: ["entryId"])
            try db.create(index: "idx_entryTag_tagId", on: "entryTag", columns: ["tagId"])
        }
    }

    override func tearDown() {
        dbQueue = nil
        super.tearDown()
    }

    // MARK: - Helper Methods

    /// `Entry` rejects IDs that are not UUIDs.
    private func uuid(_ n: Int) -> String {
        "00000000-0000-0000-0000-00000000000\(n)"
    }

    private func createEntry(id: String, note: String) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "INSERT INTO entry (id, date, note) VALUES (?, ?, ?)",
                arguments: [id.uppercased(), Date(), note]
            )
        }
    }

    private func createTag(name: String) throws -> Int64 {
        try dbQueue.write { db in
            try db.execute(sql: "INSERT INTO tag (name) VALUES (?)", arguments: [name])
            return db.lastInsertedRowID
        }
    }

    private func createEntryTag(entryId: String, tagId: Int64) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "INSERT INTO entryTag (entryId, tagId) VALUES (?, ?)",
                arguments: [entryId.uppercased(), tagId]
            )
        }
    }

    private func countEntryTags() throws -> Int {
        try dbQueue.read { db in
            try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entryTag") ?? 0
        }
    }

    private func getEntryTags(entryId: String) throws -> [(entryId: String, tagId: Int64)] {
        try dbQueue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM entryTag WHERE entryId = ?", arguments: [entryId.uppercased()])
                .map { (entryId: $0["entryId"], tagId: $0["tagId"]) }
        }
    }

    // MARK: - Migration Tests

    func testMigration_CreatesMissingAssociations() throws {
        // Create entries with tags but NO associations (simulating the bug)
        try createEntry(id: uuid(1), note: "This is #bug-123 and #feature-1")
        try createEntry(id: uuid(2), note: "Another #bug-123 here")

        // Create the tags manually (as if they were created but associations failed)
        let bugTagId = try createTag(name: "bug-123")
        let featureTagId = try createTag(name: "feature-1")

        // Verify no associations exist before migration
        XCTAssertEqual(try countEntryTags(), 0, "Should start with no associations")

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Verify associations were created
        XCTAssertEqual(try countEntryTags(), 3, "Should create 3 associations")

        let entry1Tags = try getEntryTags(entryId: uuid(1))
        XCTAssertEqual(entry1Tags.count, 2, "Entry 1 should have 2 tag associations")
        XCTAssertTrue(entry1Tags.contains { $0.tagId == bugTagId })
        XCTAssertTrue(entry1Tags.contains { $0.tagId == featureTagId })

        let entry2Tags = try getEntryTags(entryId: uuid(2))
        XCTAssertEqual(entry2Tags.count, 1, "Entry 2 should have 1 tag association")
        XCTAssertTrue(entry2Tags.contains { $0.tagId == bugTagId })
    }

    func testMigration_IdempotentWhenRerun() throws {
        // Create entry with tag
        try createEntry(id: uuid(1), note: "This is #test-tag")
        let tagId = try createTag(name: "test-tag")
        try createEntryTag(entryId: uuid(1), tagId: tagId)

        // Verify 1 association exists
        XCTAssertEqual(try countEntryTags(), 1)

        // Run migration first time
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Should still have 1 association (not duplicated)
        XCTAssertEqual(try countEntryTags(), 1, "Should not create duplicate associations")

        // Run migration second time
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Should still have 1 association
        XCTAssertEqual(try countEntryTags(), 1, "Should remain idempotent on second run")
    }

    func testMigration_PreservesExistingAssociations() throws {
        // Create entry with existing valid associations
        try createEntry(id: uuid(1), note: "This is #existing and #new")
        let existingTagId = try createTag(name: "existing")
        try createEntryTag(entryId: uuid(1), tagId: existingTagId)

        // One association exists, one is missing
        XCTAssertEqual(try countEntryTags(), 1)

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Should now have both associations
        XCTAssertEqual(try countEntryTags(), 2, "Should add missing association without touching existing")

        let entry1Tags = try getEntryTags(entryId: uuid(1))
        XCTAssertEqual(entry1Tags.count, 2)
    }

    func testMigration_PreservesEntryCount() throws {
        // Create multiple entries
        try createEntry(id: uuid(1), note: "First #tag1")
        try createEntry(id: uuid(2), note: "Second #tag2")
        try createEntry(id: uuid(3), note: "Third #tag3")

        let entryCountBefore = try dbQueue.read { db in
            try Entry.fetchCount(db)
        }
        XCTAssertEqual(entryCountBefore, 3)

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Verify entry count unchanged
        let entryCountAfter = try dbQueue.read { db in
            try Entry.fetchCount(db)
        }
        XCTAssertEqual(entryCountAfter, 3, "Migration should not modify entries")
        XCTAssertEqual(entryCountBefore, entryCountAfter)
    }

    func testMigration_HandlesEntriesWithoutTags() throws {
        // Create entries without any tags
        try createEntry(id: uuid(1), note: "No tags here")
        try createEntry(id: uuid(2), note: "Also no tags")

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Should create no associations
        XCTAssertEqual(try countEntryTags(), 0, "Should not create associations for entries without tags")
    }

    func testMigration_HandlesEmptyDatabase() throws {
        // Run migration on empty database
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Should complete without error
        XCTAssertEqual(try countEntryTags(), 0)
    }

    func testMigration_CreatesNewTagsWhenNeeded() throws {
        // Create entry with tag that doesn't exist in tag table yet
        try createEntry(id: uuid(1), note: "This is #brand-new-tag")

        // Verify tag doesn't exist
        let tagCountBefore = try dbQueue.read { db in
            try Tag.fetchCount(db)
        }
        XCTAssertEqual(tagCountBefore, 0)

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Verify tag was created
        let tagCountAfter = try dbQueue.read { db in
            try Tag.fetchCount(db)
        }
        XCTAssertEqual(tagCountAfter, 1, "Migration should create missing tags")

        // Verify association was created
        XCTAssertEqual(try countEntryTags(), 1)
    }

    func testMigration_HandlesMultipleEntriesSameTag() throws {
        // Create multiple entries with the same tag (no associations)
        try createEntry(id: uuid(1), note: "First #shared")
        try createEntry(id: uuid(2), note: "Second #shared")
        try createEntry(id: uuid(3), note: "Third #shared")

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Verify all associations were created
        XCTAssertEqual(try countEntryTags(), 3, "Should create associations for all entries")

        // Verify only one tag was created
        let tagCount = try dbQueue.read { db in
            try Tag.fetchCount(db)
        }
        XCTAssertEqual(tagCount, 1, "Should create only one tag for shared tag name")
    }

    func testMigration_HandlesMixedScenario() throws {
        // Complex real-world scenario
        // Entry 1: Has tags in text, one association exists, one missing
        try createEntry(id: uuid(1), note: "This is #bug-1 and #feature-1")
        let bug1Id = try createTag(name: "bug-1")
        try createEntryTag(entryId: uuid(1), tagId: bug1Id)

        // Entry 2: Has tags in text, no associations
        try createEntry(id: uuid(2), note: "Another #bug-2")

        // Entry 3: No tags
        try createEntry(id: uuid(3), note: "No tags here")

        // Entry 4: Tags exist, associations missing
        try createEntry(id: uuid(4), note: "Testing #feature-2")
        _ = try createTag(name: "feature-2")

        XCTAssertEqual(try countEntryTags(), 1, "Should start with 1 association")

        // Run migration
        try dbQueue.write { db in
            try MigrationV5_FixMissingTagAssociations.migrate(db)
        }

        // Verify final state
        XCTAssertEqual(try countEntryTags(), 4, "Should have 4 total associations")

        // Verify each entry
        XCTAssertEqual(try getEntryTags(entryId: uuid(1)).count, 2)
        XCTAssertEqual(try getEntryTags(entryId: uuid(2)).count, 1)
        XCTAssertEqual(try getEntryTags(entryId: uuid(3)).count, 0)
        XCTAssertEqual(try getEntryTags(entryId: uuid(4)).count, 1)
    }
}
