//
//  HistoryView.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import SwiftUI
import Combine
import GRDB
import GRDBQuery
import KeyboardShortcuts

struct HistoryView: View {
    @ObservedObject var appState: AppState
    
    var empty: some View {
        HStack(alignment: .center) {
            Image(systemName: "pencil.line")
            VStack(alignment: .leading) {
                Text("Your notes will show up here.")
                // The shortcut has a default so something should always show up here
                if let shortcut = KeyboardShortcuts.Name.showNotes.shortcut {
                    Text("Press \(shortcut.description) to open up the note window.")
                }
                Text("Go ahead and write something!")
            }
        }
        .foregroundStyle(.gray)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    var dateFilter: some View {
        // Date filter section
        HStack(spacing: 8) {
            Picker("Filter:", selection: $appState.historyFilter.type) {
                ForEach(HistoryFilterType.allCases, id: \.self) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .fixedSize()
            .onChange(of: appState.historyFilter.type) { _, newValue in
                appState.updateHistoryFilterDates(newValue)
                appState.refreshHistory()
            }

            DatePicker("From:", selection: $appState.historyFilter.fromDate, displayedComponents: [.date, .hourAndMinute])
                .fixedSize()
                .onChange(of: appState.historyFilter.fromDate) { _, _ in
                    if appState.historyFilter.type != .custom {
                        appState.historyFilter.type = .custom
                    }
                    appState.refreshHistory()
                }

            DatePicker("To:", selection: $appState.historyFilter.toDate, displayedComponents: [.date, .hourAndMinute])
                .fixedSize()
                .onChange(of: appState.historyFilter.toDate) { _, _ in
                    if appState.historyFilter.type != .custom {
                        appState.historyFilter.type = .custom
                    }
                    appState.refreshHistory()
                }
        }

    }
    
    var tagFilter: some View {
        // Tag search field
        HStack(spacing: 8) {
            Image(systemName: "tag")
                .foregroundColor(.secondary)
            TextField("Search by tag prefix...", text: $appState.historyFilter.tagSearch)
                .textFieldStyle(.roundedBorder)
                .onChange(of: appState.historyFilter.tagSearch) { _, _ in
                    appState.refreshHistory()
                }
            if !appState.historyFilter.tagSearch.isEmpty {
                Button(action: {
                    appState.historyFilter.tagSearch = ""
                    appState.refreshHistory()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    var filters: some View {
        VStack(spacing: 8) {
            dateFilter
            tagFilter
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            self.filters

            Divider()

            // History list
            if appState.noteHistory.isEmpty {
                self.empty
            } else {
                VStack(spacing: 0) {
                    List(appState.noteHistory) { note in
                        EntryView(entry: note, appState: appState)
                            .padding(.horizontal, 2)
                            .padding(.vertical, 4)
                            .listRowSeparator(.visible)
                            // sarunw to the save again
                            // https://sarunw.com/posts/swiftui-list-row-separator-insets/
                            .alignmentGuide(.listRowSeparatorLeading) { _ in
                                return -8
                            }
                    }
                    .listStyle(.plain)
                

                    // Pagination controls
                    if appState.pagination.totalPages > 1 {
                        Divider()
                        HStack {
                            Button(action: {
                                if appState.pagination.currentPage > 0 {
                                    appState.pagination.currentPage -= 1
                                    appState.observeHistory()
                                }
                            }) {
                                Image(systemName: "chevron.left")
                            }
                            .disabled(appState.pagination.currentPage == 0)

                            Text("Page \(appState.pagination.currentPage + 1) of \(appState.pagination.totalPages)")
                                .font(.caption)

                            Button(action: {
                                if appState.pagination.currentPage < appState.pagination.totalPages - 1 {
                                    appState.pagination.currentPage += 1
                                    appState.observeHistory()
                                }
                            }) {
                                Image(systemName: "chevron.right")
                            }
                            .disabled(appState.pagination.currentPage >= appState.pagination.totalPages - 1)
                        }
                        .padding(8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    HistoryView(appState: .mock())
}

#Preview("Empty History") {
    HistoryView(appState: .emptyMock())
}

#Preview("Large History") {
    HistoryView(appState: .largeMock())
}
