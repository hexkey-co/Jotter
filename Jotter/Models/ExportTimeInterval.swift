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
        switch self {
        case .allTime:
            return nil
        case .last24Hours:
            return DateRangeCalculator.last24Hours()
        case .yesterday:
            return DateRangeCalculator.yesterday()
        case .last7Days:
            return DateRangeCalculator.last7Days()
        case .custom(let from, let to):
            return (from: from, to: to)
        }
    }
}
