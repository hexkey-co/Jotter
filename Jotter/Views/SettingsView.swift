//
//  SettingsView.swift
//  Test
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI
import KeyboardShortcuts
import UniformTypeIdentifiers

struct SettingsView: View {

    @StateObject var appState: AppState

    @State private var fontPickerDelegate: FontPickerDelegate?
    @State private var exportFormat: SupportedExtensions = .json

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
            
            Divider()
                .padding(.bottom)
            
            VStack(alignment: .leading) {
                Text("Export").font(.headline)
                HStack {
                    Picker("Format:", selection: $exportFormat) {
                        Text(".json").tag(SupportedExtensions.json)
                        Text(".txt").tag(SupportedExtensions.txt)
                    }
                    .fixedSize()

                    Button("Export History") {
                        appState.exportData(format: exportFormat)
                    }
                }
            }
        }
        .padding()
    }
}


#Preview {
    SettingsView(appState: .mock())
}
