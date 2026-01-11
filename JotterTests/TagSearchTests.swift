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

    // MARK: - Autocomplete Tag Search Tests (Queries.searchTags)

    func testSearchTags_BasicPrefix() async throws {
        // Create entries with various tags
        appState.noteContent = "This is #bug-123"
        appState.saveNoteContent()

        appState.noteContent = "This is #bug-456"
        appState.saveNoteContent()

        appState.noteContent = "This is #feature-1"
        appState.saveNoteContent()

        // Search for tags starting with "bug"
        let results = try await Queries.searchTags(prefix: "bug", in: appState.dbQueue)

        XCTAssertEqual(results.count, 2, "Should find 2 tags starting with 'bug'")
        XCTAssertTrue(results.contains("bug-123"))
        XCTAssertTrue(results.contains("bug-456"))
        XCTAssertFalse(results.contains("feature-1"))
    }

    func testSearchTags_CaseInsensitive() async throws {
        appState.noteContent = "This is #Bug-123"
        appState.saveNoteContent()

        appState.noteContent = "This is #BUG-456"
        appState.saveNoteContent()

        appState.noteContent = "This is #bug-789"
        appState.saveNoteContent()

        // Search with lowercase should find all case variants
        let lowercaseResults = try await Queries.searchTags(prefix: "bug", in: appState.dbQueue)
        XCTAssertEqual(lowercaseResults.count, 3, "Lowercase search should find all variants")

        // Search with uppercase should also find all
        let uppercaseResults = try await Queries.searchTags(prefix: "BUG", in: appState.dbQueue)
        XCTAssertEqual(uppercaseResults.count, 3, "Uppercase search should find all variants")

        // Search with mixed case
        let mixedResults = try await Queries.searchTags(prefix: "Bug", in: appState.dbQueue)
        XCTAssertEqual(mixedResults.count, 3, "Mixed case search should find all variants")
    }

    func testSearchTags_EmptyPrefix() async throws {
        appState.noteContent = "This is #tag1"
        appState.saveNoteContent()

        // Empty prefix should return empty array
        let results = try await Queries.searchTags(prefix: "", in: appState.dbQueue)
        XCTAssertEqual(results.count, 0, "Empty prefix should return no results")
    }

    func testSearchTags_WhitespacePrefix() async throws {
        appState.noteContent = "This is #tag1"
        appState.saveNoteContent()

        // Whitespace-only prefix should return empty array
        let results = try await Queries.searchTags(prefix: "   ", in: appState.dbQueue)
        XCTAssertEqual(results.count, 0, "Whitespace prefix should return no results")
    }

    func testSearchTags_WithHashSymbol() async throws {
        appState.noteContent = "This is #test-tag"
        appState.saveNoteContent()

        // Hash symbol should be stripped automatically
        let results = try await Queries.searchTags(prefix: "#test", in: appState.dbQueue)
        XCTAssertEqual(results.count, 1, "Should find tag even with # prefix")
        XCTAssertTrue(results.contains("test-tag"))
    }

    func testSearchTags_AlphabeticalOrder() async throws {
        appState.noteContent = "This is #zebra"
        appState.saveNoteContent()

        appState.noteContent = "This is #alpha"
        appState.saveNoteContent()

        appState.noteContent = "This is #beta"
        appState.saveNoteContent()

        // Results should be alphabetically ordered
        let results = try await Queries.searchTags(prefix: "", limit: 10, in: appState.dbQueue)
        // Note: empty prefix returns [] due to guard, so test with a common prefix instead

        appState.noteContent = "This is #test-z"
        appState.saveNoteContent()

        appState.noteContent = "This is #test-a"
        appState.saveNoteContent()

        appState.noteContent = "This is #test-m"
        appState.saveNoteContent()

        let testResults = try await Queries.searchTags(prefix: "test", in: appState.dbQueue)
        XCTAssertEqual(testResults, ["test-a", "test-m", "test-z"], "Results should be alphabetically sorted")
    }

    func testSearchTags_RespectLimit() async throws {
        // Create 15 tags with same prefix
        for i in 1...15 {
            appState.noteContent = "This is #item-\(i)"
            appState.saveNoteContent()
        }

        // Default limit is 10
        let defaultResults = try await Queries.searchTags(prefix: "item", in: appState.dbQueue)
        XCTAssertEqual(defaultResults.count, 10, "Should respect default limit of 10")

        // Custom limit
        let limitedResults = try await Queries.searchTags(prefix: "item", limit: 5, in: appState.dbQueue)
        XCTAssertEqual(limitedResults.count, 5, "Should respect custom limit of 5")
    }

    func testSearchTags_NoDuplicates() async throws {
        // Create multiple entries with same tag
        appState.noteContent = "First #duplicate"
        appState.saveNoteContent()

        appState.noteContent = "Second #duplicate"
        appState.saveNoteContent()

        appState.noteContent = "Third #duplicate"
        appState.saveNoteContent()

        // Should return only one instance of the tag
        let results = try await Queries.searchTags(prefix: "dup", in: appState.dbQueue)
        XCTAssertEqual(results.count, 1, "Should return unique tags only")
        XCTAssertEqual(results.first, "duplicate")
    }

    func testSearchTags_SpecialCharacters() async throws {
        appState.noteContent = "This is #test-one"
        appState.saveNoteContent()

        appState.noteContent = "This is #test_two"
        appState.saveNoteContent()

        appState.noteContent = "This is #test.three"
        appState.saveNoteContent()

        // Should find all tags starting with "test"
        let results = try await Queries.searchTags(prefix: "test", in: appState.dbQueue)
        XCTAssertEqual(results.count, 3, "Should find tags with special characters")
    }

    func testSearchTags_NoMatches() async throws {
        appState.noteContent = "This is #apple"
        appState.saveNoteContent()

        appState.noteContent = "This is #banana"
        appState.saveNoteContent()

        // Search for non-existent prefix
        let results = try await Queries.searchTags(prefix: "zebra", in: appState.dbQueue)
        XCTAssertEqual(results.count, 0, "Should return empty array when no matches")
    }
}
