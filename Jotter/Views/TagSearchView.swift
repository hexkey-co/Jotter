//
//  TagSearchView.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import SwiftUI
import GRDB

/// Reusable tag search component with autocomplete and clear button.
///
/// Provides a text field for searching tags by prefix with the following features:
/// - **Autocomplete**: Shows up to 10 matching tags as you type (150ms debounced)
/// - **Keyboard Navigation**: Arrow keys to navigate, Return to select, Escape to close
/// - **Clear Button**: Appears when text is present to quickly clear the search
///
/// ## Usage
/// ```swift
/// TagSearchView(
///     searchText: $filter.tagSearch,
///     onSearchChange: { /* refresh filtered results */ },
///     fetchSuggestions: { prefix in
///         await appState.searchTags(prefix: prefix)
///     }
/// )
/// ```
///
/// ## State Management
/// Uses `isProgrammaticUpdate` flag to prevent SwiftUI "publishing during view updates"
/// warnings when selecting from autocomplete. All programmatic text updates are wrapped
/// in `Task { @MainActor in }` to defer state changes to the next run loop.
///
/// - Parameters:
///   - searchText: Binding to the current search text
///   - onSearchChange: Callback invoked when search text changes (debounced for user typing)
///   - fetchSuggestions: Async function to fetch tag suggestions for a given prefix
struct TagSearchView: View {
    @Binding var searchText: String
    var onSearchChange: () -> Void
    var fetchSuggestions: (String) async -> [String]

    @State private var suggestions: [String] = []
    @State private var showSuggestions: Bool = false
    @State private var searchTask: Task<Void, Never>?
    @State private var selectedIndex: Int = -1
    @State private var isProgrammaticUpdate: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "tag")
                .foregroundColor(.secondary)

            TextField("Search by tag prefix...", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .onChange(of: searchText) { _, newValue in
                    // Skip onChange when programmatically updating to avoid publishing during view updates
                    guard !isProgrammaticUpdate else {
                        isProgrammaticUpdate = false
                        return
                    }
                    handleSearchChange(newValue)
                }
                .onKeyPress(.downArrow) {
                    if showSuggestions && !suggestions.isEmpty {
                        selectedIndex = min(selectedIndex + 1, suggestions.count - 1)
                        return .handled
                    }
                    return .ignored
                }
                .onKeyPress(.upArrow) {
                    if showSuggestions && !suggestions.isEmpty {
                        selectedIndex = max(selectedIndex - 1, 0)
                        return .handled
                    }
                    return .ignored
                }
                .onKeyPress(.return) {
                    if showSuggestions && selectedIndex >= 0 && selectedIndex < suggestions.count {
                        selectTag(suggestions[selectedIndex])
                        return .handled
                    }
                    return .ignored
                }
                .onKeyPress(.escape) {
                    if showSuggestions {
                        showSuggestions = false
                        suggestions = []
                        selectedIndex = -1
                        return .handled
                    }
                    return .ignored
                }

            if !searchText.isEmpty {
                Button(action: {
                    updateSearchTextProgrammatically("")
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if showSuggestions && !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(suggestions.enumerated()), id: \.element) { index, tag in
                        Button(action: {
                            selectTag(tag)
                        }) {
                            HStack {
                                Text("#\(tag)")
                                    .foregroundColor(.primary)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .background(selectedIndex == index ? Color(NSColor.selectedControlColor) : Color(NSColor.controlBackgroundColor))
                        .onHover { isHovered in
                            if isHovered {
                                selectedIndex = index
                                NSCursor.pointingHand.push()
                            } else {
                                NSCursor.pop()
                            }
                        }

                        if tag != suggestions.last {
                            Divider()
                        }
                    }
                }
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)
                .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
                .padding(.bottom, 28)
                .padding(.leading, 26)
                .frame(width: 250)
                .zIndex(1000)
            }
        }
    }

    private func handleSearchChange(_ newValue: String) {
        // Cancel previous search task
        searchTask?.cancel()

        // Start new search with debounce
        searchTask = Task {
            // Small debounce
            try? await Task.sleep(nanoseconds: 150_000_000) // 150ms

            guard !Task.isCancelled else { return }

            if newValue.isEmpty {
                await MainActor.run {
                    showSuggestions = false
                    suggestions = []
                    selectedIndex = -1
                }
                // Defer parent callback to next run loop to avoid publishing during view updates
                Task { @MainActor in
                    onSearchChange()
                }
            } else {
                let results = await fetchSuggestions(newValue)
                await MainActor.run {
                    suggestions = results
                    showSuggestions = !results.isEmpty
                    selectedIndex = results.isEmpty ? -1 : 0
                }
                // Defer parent callback to next run loop to avoid publishing during view updates
                Task { @MainActor in
                    onSearchChange()
                }
            }
        }
    }

    private func selectTag(_ tag: String) {
        updateSearchTextProgrammatically(tag)
    }

    /// Updates the search text programmatically (from button actions, not user typing).
    ///
    /// This method:
    /// - Cancels any pending debounced search
    /// - Updates the search text and clears autocomplete UI
    /// - Uses `isProgrammaticUpdate` flag to prevent `.onChange` from triggering another search
    /// - Defers all state updates to the next run loop to avoid SwiftUI warnings
    /// - Notifies the parent via `onSearchChange()`
    private func updateSearchTextProgrammatically(_ newText: String) {
        // Cancel any pending debounced search
        searchTask?.cancel()

        // Defer all state updates to next run loop to avoid publishing during view updates
        Task { @MainActor in
            // onChange resets the flag, but does not run when the text stays the same
            isProgrammaticUpdate = newText != searchText
            searchText = newText
            showSuggestions = false
            suggestions = []
            selectedIndex = -1
            onSearchChange()
        }
    }
}
