//
//  HistoryControlsView.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import SwiftUI

/// Unified filter and pagination controls for history view with adaptive layout.
struct HistoryControlsView: View {
    @Binding var filter: HistoryFilter
    var pagination: PaginationState
    var onFilterChange: () -> Void
    var onDateChange: (HistoryFilterType) -> Void
    var onPageChange: (Int) -> Void
    var appState: AppState

    private var paginationControls: some View {
        HStack(spacing: 8) {
            Button(action: {
                if pagination.currentPage > 0 {
                    onPageChange(pagination.currentPage - 1)
                }
            }) {
                Image(systemName: "chevron.left")
            }
            .disabled(pagination.currentPage == 0)

            Text("Page \(pagination.currentPage + 1) of \(pagination.totalPages)")
                .font(.caption)

            Button(action: {
                if pagination.currentPage < pagination.totalPages - 1 {
                    onPageChange(pagination.currentPage + 1)
                }
            }) {
                Image(systemName: "chevron.right")
            }
            .disabled(pagination.currentPage >= pagination.totalPages - 1)
        }
    }

    var body: some View {
        ViewThatFits {
            // Wide layout - two rows with horizontal arrangement
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TagSearchView(
                        searchText: $filter.tagSearch,
                        onSearchChange: onFilterChange,
                        fetchSuggestions: { prefix in
                            await appState.searchTags(prefix: prefix)
                        }
                    )

                    Spacer()

                    if pagination.totalPages > 1 {
                        paginationControls
                    }
                }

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

                    if filter.type == .custom {
                        DatePicker("From:", selection: $filter.fromDate, displayedComponents: [.date, .hourAndMinute])
                            .fixedSize()
                            .onChange(of: filter.fromDate) { _, _ in
                                onFilterChange()
                            }

                        DatePicker("To:", selection: $filter.toDate, displayedComponents: [.date, .hourAndMinute])
                            .fixedSize()
                            .onChange(of: filter.toDate) { _, _ in
                                onFilterChange()
                            }
                    }

                    Spacer()
                }
            }

            // Narrow layout - vertical stacking
            VStack(alignment: .leading, spacing: 8) {
                if pagination.totalPages > 1 {
                    paginationControls
                        .frame(maxWidth: .infinity)
                }

                TagSearchView(
                    searchText: $filter.tagSearch,
                    onSearchChange: onFilterChange,
                    fetchSuggestions: { prefix in
                        await appState.searchTags(prefix: prefix)
                    }
                )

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

                if filter.type == .custom {
                    DatePicker("From:", selection: $filter.fromDate, displayedComponents: [.date, .hourAndMinute])
                        .fixedSize()
                        .onChange(of: filter.fromDate) { _, _ in
                            onFilterChange()
                        }

                    DatePicker("To:", selection: $filter.toDate, displayedComponents: [.date, .hourAndMinute])
                        .fixedSize()
                        .onChange(of: filter.toDate) { _, _ in
                            onFilterChange()
                        }
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor))
    }
}
