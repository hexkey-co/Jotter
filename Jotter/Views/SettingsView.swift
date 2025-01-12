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
            FontSelectionView(
                selectedFont: appState.noteFont,
                prefixText: "Note Font —"
            )
            
            KeyboardShortcuts.Recorder("Show note shortcut", name: .showNotes)
        }
        .padding()
    }
    
}

#Preview {
    SettingsView(appState: .mock())
}
