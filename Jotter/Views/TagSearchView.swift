//
//  TagSearchView.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import SwiftUI

/// Reusable tag search component with clear button.
struct TagSearchView: View {
    @Binding var searchText: String
    var onSearchChange: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "tag")
                .foregroundColor(.secondary)

            TextField("Search by tag prefix...", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .onChange(of: searchText) { _, _ in
                    onSearchChange()
                }

            if !searchText.isEmpty {
                Button(action: {
                    searchText = ""
                    onSearchChange()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
