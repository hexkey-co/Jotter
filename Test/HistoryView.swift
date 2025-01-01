//
//  HistoryView.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import SwiftUI

struct HistoryView: View {
    @StateObject var appState: AppState
    
    var body: some View {
        VStack {
            List(appState.queryHistory(), id: \.self) { note in
                Entry.View(entry: note)
            }
            .listRowSeparator(.automatic)
            .clipShape(.rect(cornerRadius: 8.0))
        }
        .clipShape(.rect(cornerRadius: 8.0))
    }
}

#Preview {
    HistoryView(appState: .mock())
}
