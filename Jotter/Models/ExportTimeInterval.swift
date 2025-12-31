//
//  ExportTimeInterval.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation

enum ExportTimeInterval {
    case allTime
    case last24Hours
    case yesterday
    case last7Days
    case custom(from: Date, to: Date)

    var dateRange: (from: Date, to: Date)? {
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
        case .custom(let from, let to):
            return (from: from, to: to)
        }
    }
}
