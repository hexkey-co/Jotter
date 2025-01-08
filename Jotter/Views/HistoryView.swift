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

struct HistoryView: View {
    @ObservedObject var appState: AppState
    
    var body: some View {
        VStack {
            List(appState.noteHistory, id: \.self) { note in
                Entry.View(entry: note, appState: appState)
            }
        }
    }
}

#Preview {
    HistoryView(appState: .mock())
}
