//
//  HistoryFilterType.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation

enum HistoryFilterType: String, CaseIterable {
    case last24Hours = "Last 24 Hours"
    case yesterday = "Yesterday"
    case last7Days = "Last 7 Days"
    case allTime = "All Time"
    case custom = "Custom"

    func dateRange(from customFrom: Date, to customTo: Date) -> (from: Date, to: Date)? {
        switch self {
        case .allTime:
            return nil
        case .last24Hours:
            return DateRangeCalculator.last24Hours()
        case .yesterday:
            return DateRangeCalculator.yesterday()
        case .last7Days:
            return DateRangeCalculator.last7Days()
        case .custom:
            return (from: customFrom, to: customTo)
        }
    }
}
