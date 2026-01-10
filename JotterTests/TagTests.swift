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

    // MARK: - cleanTrailingPunctuation Tests

    func testCleanTrailingPunctuation_NoChange() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "hello"), "hello")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "test123"), "test123")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "my-tag"), "my-tag")
    }

    func testCleanTrailingPunctuation_SingleCharacter() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "idea:"), "idea")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "bug!"), "bug")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "what?"), "what")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "done."), "done")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "test,"), "test")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "item;"), "item")
    }

    func testCleanTrailingPunctuation_MultiplePunctuation() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "punctuation..."), "punctuation")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "tag:,;"), "tag")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "another!?="), "another")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "test---"), "test")
    }

    func testCleanTrailingPunctuation_EndsWithLetter() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "word"), "word")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "ABC"), "ABC")
    }

    func testCleanTrailingPunctuation_EndsWithNumber() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "test123"), "test123")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "bug-456:"), "bug-456")
    }

    func testCleanTrailingPunctuation_EndsWithEmoji() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "happy😊"), "happy😊")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "fire🔥!"), "fire🔥")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "party🎉!!!"), "party🎉")
    }

    func testCleanTrailingPunctuation_AllPunctuation() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "!!!"), "")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "???"), "")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "..."), "")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: ":;,"), "")
    }

    func testCleanTrailingPunctuation_EmptyString() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: ""), "")
    }

    func testCleanTrailingPunctuation_PunctuationInMiddle() {
        // Only trailing punctuation should be removed
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "hello-world:"), "hello-world")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "test_case!"), "test_case")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "my.tag.name."), "my.tag.name")
    }

    func testCleanTrailingPunctuation_PreservesInternalDashes() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "my-tag:"), "my-tag")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "another-one!"), "another-one")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "test_case?"), "test_case")
    }

    func testCleanTrailingPunctuation_MixedCase() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "CamelCase:"), "CamelCase")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "UPPERCASE!"), "UPPERCASE")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "lowercase?"), "lowercase")
    }

    func testCleanTrailingPunctuation_Unicode() {
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "café:"), "café")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "naïve!"), "naïve")
        XCTAssertEqual(Tag.cleanTrailingPunctuation(from: "日本語."), "日本語")
    }
}
