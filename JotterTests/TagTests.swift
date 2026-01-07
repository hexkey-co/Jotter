//
//  TagTests.swift
//  JotterTests
//
//  Created by José Duarte on 06/01/2025.
//

import XCTest
@testable import Jotter

final class TagTests: XCTestCase {

    func testSingleTag() {
        let result = Tag.extractTags(from: "Hello #world")
        XCTAssertEqual(result, ["world"])
    }

    func testMultipleTags() {
        let result = Tag.extractTags(from: "Testing #hello #world #123")
        XCTAssertEqual(result, ["hello", "world", "123"])
    }

    func testTagsWithDashesAndUnderscores() {
        let result = Tag.extractTags(from: "#tag-with-dash and #tag_with_underscore")
        XCTAssertEqual(result, ["tag-with-dash", "tag_with_underscore"])
    }

    func testNoTags() {
        let result = Tag.extractTags(from: "No tags here")
        XCTAssertEqual(result, [])
    }

    func testDoubleHashes() {
        let result = Tag.extractTags(from: "Multiple ##hashes")
        XCTAssertEqual(result, ["hashes"])
    }

    func testTagsAtStartAndEnd() {
        let result = Tag.extractTags(from: "#start middle #end")
        XCTAssertEqual(result, ["start", "end"])
    }

    func testTagsWithSpecialCharacters() {
        let result = Tag.extractTags(from: "Special chars #test! #another@")
        XCTAssertEqual(result, ["test", "another"])
    }

    func testTrailingPunctuation() {
        let result = Tag.extractTags(from: "#idea: #bug! #what? #done=")
        XCTAssertEqual(result, ["idea", "bug", "what", "done"])
    }

    func testTrailingMultiplePunctuation() {
        let result = Tag.extractTags(from: "#tag:,; #another!?= #test---")
        XCTAssertEqual(result, ["tag", "another", "test"])
    }

    func testTrailingPunctuationWithDashes() {
        let result = Tag.extractTags(from: "#my-tag: #another-one! #test_case?")
        XCTAssertEqual(result, ["my-tag", "another-one", "test_case"])
    }

    func testEmoji() {
        let result = Tag.extractTags(from: "#happy😊 #fire🔥!")
        XCTAssertEqual(result, ["happy😊", "fire🔥"])
    }

    func testOnlyPunctuation() {
        let result = Tag.extractTags(from: "#!!! #???")
        XCTAssertEqual(result, [])
    }

    func testMixedContent() {
        let result = Tag.extractTags(from: "Working on #bug-123: fixed the issue! #done.")
        XCTAssertEqual(result, ["bug-123", "done"])
    }
}
