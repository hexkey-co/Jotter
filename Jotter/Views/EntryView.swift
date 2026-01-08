//
//  EntryView.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import SwiftUI
import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "EntryView")

struct EntryView: SwiftUI.View {
    let entry: Entry
    @ObservedObject var appState: AppState

    @State private var lineIsHovered: Bool = false
    @State private var showCopiedFeedback = false
    @State private var showDeleteError = false
    @State private var deleteErrorMessage = ""
    @State private var feedbackTask: Task<Void, Never>?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm @ yyyy-MM-dd"
        return formatter
    }()

    private func deleteEntry() {
        do {
            try appState.dbQueue.write { db -> Void in
                try entry.delete(db)
            }
            logger.debug("Entry deleted successfully")
        } catch {
            logger.error("Failed to delete entry: \(error.localizedDescription, privacy: .private)")
            deleteErrorMessage = error.localizedDescription
            showDeleteError = true
        }
    }

    var body: some SwiftUI.View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Self.dateFormatter.string(from: entry.date))")
                    .fontDesign(.monospaced)
                    .font(.system(size: FontSize.entryDate))
                    .foregroundStyle(.secondary)

                Text(entry.note)
                    .fontDesign(.rounded)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            Button {
                let clipboard = NSPasteboard.general
                // Clear existing clipboard contents to ensure proper ownership transfer
                // and prevent conflicts with previous clipboard data types
                clipboard.clearContents()
                clipboard.setString(entry.note, forType: .string)

                // Cancel any existing feedback task
                feedbackTask?.cancel()

                showCopiedFeedback = true
                // Use Task with proper cancellation instead of DispatchQueue.asyncAfter
                feedbackTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(UITiming.copiedFeedbackDuration * 1_000_000_000))
                    if !Task.isCancelled {
                        showCopiedFeedback = false
                    }
                }
            } label: {
                if showCopiedFeedback {
                    Image(systemName: "checkmark")
                } else {
                    Image(systemName: "document.on.document")
                }
            }
            .opacity(lineIsHovered ? 1.0 : 0.0)
            .buttonStyle(.borderless)
            .overlay(alignment: .trailing) {
                if showCopiedFeedback {
                    Text("Copied")
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.thinMaterial)
                        .cornerRadius(4)
                        .offset(x: -20)
                        .transition(.opacity)
                        .fixedSize()
                }
            }
            .animation(.easeInOut(duration: 0.3), value: showCopiedFeedback)

            Button {
                deleteEntry()
            } label: {
                Image(systemName: "trash")
            }
            .opacity(lineIsHovered ? 1.0 : 0.0)
            .buttonStyle(.borderless)
        }
        .onHover { hovered in
            lineIsHovered = hovered
        }
        .alert("Delete Failed", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(deleteErrorMessage)
        }
        .onDisappear {
            // Cancel feedback task when view disappears to prevent crashes
            feedbackTask?.cancel()
        }
    }
}

#Preview {
    EntryView(entry: .mock(), appState: .mock())
}
