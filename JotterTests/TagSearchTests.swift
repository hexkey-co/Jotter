//
//  TagSearchTests.swift
//  JotterTests
//
//  Created by José Duarte on 07/01/2025.
//

import XCTest
import GRDB
@testable import Jotter

final class TagSearchTests: XCTestCase {
    var appState: AppState!

    override func setUp() {
        super.setUp()
        // Create a fresh AppState for each test
        appState = AppState()

        // Clear any existing data
        try! appState.dbQueue.write { db in
            try Entry.deleteAll(db)
            try Tag.deleteAll(db)
        }
    }

    override func tearDown() {
        appState = nil
        super.tearDown()
    }

    /// Helper to perform a tag search directly on the database (synchronous)
    private func searchByTag(_ searchTag: String) throws -> [Entry] {
        try appState.dbQueue.read { db in
            var query = Entry.order(Column("date").desc)

            if !searchTag.isEmpty {
                let cleanedTag = searchTag.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "#", with: "")

                let tagAlias = TableAlias()
                query = query
                    .joining(required: Entry.tags
                        .aliased(tagAlias)
                        .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [cleanedTag]))
            }

            return try query.fetchAll(db)
        }
    }

    func testPrefixSearch() throws {
        // Create entries with tags that have common prefixes
        appState.noteContent = "This is #tag-1"
        appState.saveNoteContent()

        appState.noteContent = "This is #tag-2"
        appState.saveNoteContent()

        appState.noteContent = "This is #tag-foo"
        appState.saveNoteContent()

        appState.noteContent = "This is #other"
        appState.saveNoteContent()

        // Search for "tag" prefix - should find tag-1, tag-2, tag-foo but not other
        let results = try searchByTag("tag")

        XCTAssertEqual(results.count, 3, "Should find 3 entries with tags starting with 'tag'")

        let notes = results.map { $0.note }
        XCTAssertTrue(notes.contains("This is #tag-1"))
        XCTAssertTrue(notes.contains("This is #tag-2"))
        XCTAssertTrue(notes.contains("This is #tag-foo"))
        XCTAssertFalse(notes.contains("This is #other"))
    }

    func testCaseInsensitiveSearch() throws {
        // Create entries with tags in different cases
        appState.noteContent = "This is #Tag-1"
        appState.saveNoteContent()

        appState.noteContent = "This is #TAG-2"
        appState.saveNoteContent()

        appState.noteContent = "This is #tag-3"
        appState.saveNoteContent()

        // Search with lowercase - should find all variants
        let lowercaseResults = try searchByTag("tag")
        XCTAssertEqual(lowercaseResults.count, 3, "Lowercase search should find all case variants")

        // Search with uppercase - should also find all variants
        let uppercaseResults = try searchByTag("TAG")
        XCTAssertEqual(uppercaseResults.count, 3, "Uppercase search should find all case variants")

        // Search with mixed case - should also find all variants
        let mixedCaseResults = try searchByTag("Tag")
        XCTAssertEqual(mixedCaseResults.count, 3, "Mixed case search should find all case variants")
    }

    func testPrefixWithCaseInsensitive() throws {
        // Test combination of prefix and case-insensitive matching
        appState.noteContent = "This is #Bug-123"
        appState.saveNoteContent()

        appState.noteContent = "This is #bug-456"
        appState.saveNoteContent()

        appState.noteContent = "This is #BUG-789"
        appState.saveNoteContent()

        appState.noteContent = "This is #feature-1"
        appState.saveNoteContent()

        // Search for "bug" prefix in any case
        let results = try searchByTag("bug")

        XCTAssertEqual(results.count, 3, "Should find all bug tags regardless of case")

        let notes = results.map { $0.note }
        XCTAssertTrue(notes.contains("This is #Bug-123"))
        XCTAssertTrue(notes.contains("This is #bug-456"))
        XCTAssertTrue(notes.contains("This is #BUG-789"))
        XCTAssertFalse(notes.contains("This is #feature-1"))
    }

    func testExactTagStillWorks() throws {
        // Verify that searching for exact tag names still works
        appState.noteContent = "This is #exact"
        appState.saveNoteContent()

        appState.noteContent = "This is #exact-match"
        appState.saveNoteContent()

        // Search for "exact" - should find both due to prefix matching
        let results = try searchByTag("exact")
        XCTAssertEqual(results.count, 2, "Should find both entries")
    }

    func testEmptySearch() throws {
        appState.noteContent = "This is #tag1"
        appState.saveNoteContent()

        appState.noteContent = "This is #tag2"
        appState.saveNoteContent()

        // Empty search should return all entries
        let results = try searchByTag("")
        XCTAssertEqual(results.count, 2, "Empty search should return all entries")
    }

    func testSearchWithHashSymbol() throws {
        // Test that user can include # in search and it gets stripped
        appState.noteContent = "This is #test-tag"
        appState.saveNoteContent()

        // Search with # included
        let results = try searchByTag("#test")
        XCTAssertEqual(results.count, 1, "Should find entry even when search includes #")
    }

    func testPartialTagMatch() throws {
        // Test that partial prefix matching works correctly
        appState.noteContent = "This is #feature"
        appState.saveNoteContent()

        appState.noteContent = "This is #feature-request"
        appState.saveNoteContent()

        appState.noteContent = "This is #feat-123"
        appState.saveNoteContent()

        // Search for "feat" should find all three
        let featResults = try searchByTag("feat")
        XCTAssertEqual(featResults.count, 3, "Should find all tags starting with 'feat'")

        // Search for "feature" should find only the two feature tags
        let featureResults = try searchByTag("feature")
        XCTAssertEqual(featureResults.count, 2, "Should find only tags starting with 'feature'")
    }
}
