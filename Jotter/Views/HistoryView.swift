//
//  HistoryView.swift
//  Test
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
    
    var body: some View {
        VStack {
            if appState.noteHistory.isEmpty {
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
            } else {
                List(appState.noteHistory, id: \.self) { note in
                    Entry.View(entry: note, appState: appState)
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
