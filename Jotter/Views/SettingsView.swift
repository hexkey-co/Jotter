//
//  SettingsView.swift
//  Test
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI
import KeyboardShortcuts

struct SettingsView: View {
    
    @StateObject var appState: AppState
    
    @State private var fontPickerDelegate: FontPickerDelegate?
    
    var body: some View {
        VStack(alignment: .leading) {
            VStack(alignment: .leading) {
                Text("Settings").font(.headline)
                FontSelectionView(
                    selectedFont: appState.noteFont,
                    prefixText: "Note Font —"
                )
            }
            
            Divider()
                .padding(.bottom)
            
            VStack(alignment: .leading) {
                Text("Shortcuts").font(.headline)
                HStack {
                    Text("Show Window")
                    Spacer()
                    KeyboardShortcuts.Recorder(for: .showNotes)
                }
            }
        }
        .padding()
    }
    
}

#Preview {
    SettingsView(appState: .mock())
}
