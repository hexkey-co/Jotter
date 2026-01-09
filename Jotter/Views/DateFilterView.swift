//
//  DateFilterView.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import SwiftUI

/// Reusable date filter component with type picker and date range selectors.
struct DateFilterView: View {
    @Binding var filter: HistoryFilter
    var onFilterChange: () -> Void
    var onDateChange: (HistoryFilterType) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Picker("Filter:", selection: $filter.type) {
                ForEach(HistoryFilterType.allCases, id: \.self) { filterType in
                    Text(filterType.rawValue).tag(filterType)
                }
            }
            .fixedSize()
            .onChange(of: filter.type) { _, newValue in
                onDateChange(newValue)
                onFilterChange()
            }

            DatePicker("From:", selection: $filter.fromDate, displayedComponents: [.date, .hourAndMinute])
                .fixedSize()
                .onChange(of: filter.fromDate) { _, _ in
                    if filter.type != .custom {
                        filter.type = .custom
                    }
                    onFilterChange()
                }

            DatePicker("To:", selection: $filter.toDate, displayedComponents: [.date, .hourAndMinute])
                .fixedSize()
                .onChange(of: filter.toDate) { _, _ in
                    if filter.type != .custom {
                        filter.type = .custom
                    }
                    onFilterChange()
                }
        }
    }
}
