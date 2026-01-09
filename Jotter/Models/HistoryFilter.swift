//
//  HistoryFilter.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import Foundation

/// Encapsulates all history filtering state.
///
/// Groups related filter properties for cleaner parameter passing
/// and easier state management.
struct HistoryFilter {
    var type: HistoryFilterType
    var fromDate: Date
    var toDate: Date
    var tagSearch: String

    /// Computed date range based on filter type and custom dates.
    var dateRange: (from: Date, to: Date)? {
        type.dateRange(from: fromDate, to: toDate)
    }

    /// Default filter showing all entries.
    static var `default`: HistoryFilter {
        HistoryFilter(
            type: .allTime,
            fromDate: Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date(),
            toDate: Date(),
            tagSearch: ""
        )
    }
}
