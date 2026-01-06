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
        XCTAssertEqual(result, ["test!", "another@"])
    }
}
