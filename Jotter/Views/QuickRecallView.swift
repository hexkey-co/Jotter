//
//  QuickRecallView.swift
//  Jotter
//
//  Created by José Duarte on 07/01/2025.
//

import SwiftUI
import KeyboardShortcuts

struct QuickRecallView: View {
    @ObservedObject var appState: AppState

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm @ yyyy-MM-dd"
        return formatter
    }()

    var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 48))
            VStack(spacing: 4) {
                Text("No notes yet")
                    .font(.headline)
                if let shortcut = KeyboardShortcuts.Name.showNotes.shortcut {
                    Text("Press \(shortcut.description) to create your first note")
                        .font(.caption)
                }
            }
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var body: some View {
        VStack {
            if appState.quickRecallNotes.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(appState.quickRecallNotes) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Self.dateFormatter.string(from: entry.date))
                                    .fontDesign(.monospaced)
                                    .font(.system(size: FontSize.quickRecallDate))
                                    .foregroundStyle(.secondary)

                                Text(entry.note)
                                    .fontDesign(.rounded)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)

                            if entry.id != appState.quickRecallNotes.last?.id {
                                Divider()
                            }
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
        .padding(8)
        .background(Color(nsColor: NSColor.textBackgroundColor))
        .clipShape(.rect(cornerRadius: 8.0))
    }
}

#Preview {
    QuickRecallView(appState: .mock())
}
