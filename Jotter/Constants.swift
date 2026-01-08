//
//  Constants.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import Foundation

// MARK: - Font Sizes
enum FontSize {
    static let `default`: Double = 16.0
    static let entryDate: Double = 10.0
    static let quickRecallDate: Double = 12.0
}

// MARK: - Pagination
enum Pagination {
    static let historyPageSize: Int = 50
}

// MARK: - UI Timing
enum UITiming {
    static let copiedFeedbackDuration: TimeInterval = 1.5
    static let historyRefreshDebounce: TimeInterval = 0.3
}
