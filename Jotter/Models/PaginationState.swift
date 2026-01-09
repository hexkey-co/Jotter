//
//  PaginationState.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import Foundation

/// Encapsulates pagination state for history view.
struct PaginationState {
    var currentPage: Int
    var totalPages: Int
    let pageSize: Int

    /// Default pagination starting at first page.
    static var `default`: PaginationState {
        PaginationState(
            currentPage: 0,
            totalPages: 0,
            pageSize: Pagination.historyPageSize
        )
    }

    /// Reset pagination to first page.
    mutating func reset() {
        currentPage = 0
    }
}
