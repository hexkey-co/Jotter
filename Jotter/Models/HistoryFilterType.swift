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
        let now = Date()
        let calendar = Calendar.current

        switch self {
        case .allTime:
            return nil
        case .last24Hours:
            return (from: now.addingTimeInterval(-24 * 60 * 60), to: now)
        case .yesterday:
            let startOfToday = calendar.startOfDay(for: now)
            guard let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday) else {
                return nil
            }
            return (from: startOfYesterday, to: startOfToday)
        case .last7Days:
            return (from: now.addingTimeInterval(-7 * 24 * 60 * 60), to: now)
        case .custom:
            return (from: customFrom, to: customTo)
        }
    }
}
