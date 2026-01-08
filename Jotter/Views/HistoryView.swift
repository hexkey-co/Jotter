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
            Picker("Filter:", selection: $appState.historyFilterType) {
                ForEach(HistoryFilterType.allCases, id: \.self) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .fixedSize()
            .onChange(of: appState.historyFilterType) { _, newValue in
                appState.updateHistoryFilterDates(newValue)
                appState.refreshHistory()
            }

            DatePicker("From:", selection: $appState.historyFilterFromDate, displayedComponents: [.date, .hourAndMinute])
                .fixedSize()
                .onChange(of: appState.historyFilterFromDate) { _, _ in
                    if appState.historyFilterType != .custom {
                        appState.historyFilterType = .custom
                    }
                    appState.refreshHistory()
                }
            
            DatePicker("To:", selection: $appState.historyFilterToDate, displayedComponents: [.date, .hourAndMinute])
                .fixedSize()
                .onChange(of: appState.historyFilterToDate) { _, _ in
                    if appState.historyFilterType != .custom {
                        appState.historyFilterType = .custom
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
            TextField("Search by tag prefix...", text: $appState.historyTagSearch)
                .textFieldStyle(.roundedBorder)
                .onChange(of: appState.historyTagSearch) { _, _ in
                    appState.refreshHistory()
                }
            if !appState.historyTagSearch.isEmpty {
                Button(action: {
                    appState.historyTagSearch = ""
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
                    if appState.totalPages > 1 {
                        Divider()
                        HStack {
                            Button(action: {
                                if appState.currentPage > 0 {
                                    appState.currentPage -= 1
                                    appState.observeHistory()
                                }
                            }) {
                                Image(systemName: "chevron.left")
                            }
                            .disabled(appState.currentPage == 0)

                            Text("Page \(appState.currentPage + 1) of \(appState.totalPages)")
                                .font(.caption)

                            Button(action: {
                                if appState.currentPage < appState.totalPages - 1 {
                                    appState.currentPage += 1
                                    appState.observeHistory()
                                }
                            }) {
                                Image(systemName: "chevron.right")
                            }
                            .disabled(appState.currentPage >= appState.totalPages - 1)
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
