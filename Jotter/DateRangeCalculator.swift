//
//  DateRangeCalculator.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import Foundation

/// Utility for calculating date ranges used by filters and exports
struct DateRangeCalculator {
    /// Calculates the date range for the last N hours from now
    static func last24Hours(from now: Date = Date()) -> (from: Date, to: Date) {
        return (from: now.addingTimeInterval(-24 * 60 * 60), to: now)
    }

    /// Calculates the date range for yesterday (start of yesterday to start of today)
    static func yesterday(from now: Date = Date()) -> (from: Date, to: Date)? {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: now)
        guard let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) else {
            return nil
        }
        return (from: startOfYesterday, to: startOfToday)
    }

    /// Calculates the date range for the last 7 days from now
    static func last7Days(from now: Date = Date()) -> (from: Date, to: Date) {
        return (from: now.addingTimeInterval(-7 * 24 * 60 * 60), to: now)
    }
}
