//
//  SettingsView.swift
//  Test
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI
import ShortcutRecorder

struct SettingsView: View {
    
    @StateObject var appState: AppState
    
    @State private var fontPickerDelegate: FontPickerDelegate?
    
    var body: some View {
        VStack(alignment: .leading) {
            FontSelectionView(
                selectedFont: appState.noteFont,
                prefixText: "Note Font —"
            )
            FontSelectionView(
                selectedFont: appState.historyNoteFont,
                prefixText: "History Font —"
            )
            // TODO: add shortcut recording: copy from
            // * https://github.com/pablopunk/SwiftShift
            // * https://github.com/pablopunk/SwiftShift/blob/main/Swift%20Shift/src/View/ShortcutView.swift
        }
        .padding()
    }
    
}

#Preview {
    SettingsView(appState: .mock())
}
