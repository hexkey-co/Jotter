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
    
    var body: some View {
        VStack(spacing: 0) {
            // History list
            if appState.noteHistory.isEmpty {
                self.empty
            } else {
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
            }

            // Unified controls at bottom
            Divider()
            HistoryControlsView(
                filter: $appState.historyFilter,
                pagination: appState.pagination,
                onFilterChange: { appState.refreshHistory() },
                onDateChange: { newValue in appState.updateHistoryFilterDates(newValue) },
                onPageChange: { newPage in
                    appState.pagination.currentPage = newPage
                    appState.observeHistory()
                },
                appState: appState
            )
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
