//
//  HistoryPaginationTests.swift
//  JotterTests
//

import XCTest
import GRDB
@testable import Jotter

@MainActor
final class HistoryPaginationTests: XCTestCase {
    func testDeletingTheLastNoteOfTheLastPageShowsThePreviousPage() async throws {
        let appState = AppState.emptyMock()
        let pageSize = appState.pagination.pageSize
        for i in 0...pageSize {
            appState.noteContent = "note \(i)"
            appState.saveNoteContent()
        }
        appState.pagination.currentPage = 1
        appState.observeHistory()
        XCTAssertEqual(appState.noteHistory.count, 1)

        appState.deleteEntry(appState.noteHistory[0])

        let deadline = Date().addingTimeInterval(5)
        while appState.noteHistory.count != pageSize && Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(appState.pagination.currentPage, 0)
        XCTAssertEqual(appState.noteHistory.count, pageSize)
    }
}
