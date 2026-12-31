//
//  NoteView.swift
//  Jotter
//
//  Created by José Duarte on 29/12/2024.
//

import SwiftUI

struct NoteView: View {

    // Even though it's a bit overkill, we receive full appState
    // this makes things easier, saving shouldn't be implemented here
    // the main use for this is to update the note string HERE
    // instead of doing some weird shenanigans with state somewhere else
    @StateObject var appState: AppState

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm, yyyy-MM-dd"
        return formatter
    }()

    private let username = NSUserName()

    var body: some View {
        VStack {
             TextEditor(text: $appState.noteContent)
                     .scrollIndicators(.never)
                     .padding(.bottom)
                     .font(.init(appState.noteFont.wrappedValue as CTFont))

            Text("\(username) ~ \(Self.dateFormatter.string(from: Date()))")
                .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        }
        .padding()
        // Hack to make the tight borders of the editor not look actually tight
        .background(Color(nsColor: NSColor.textBackgroundColor))
        .clipShape(.rect(cornerRadius: 8.0))
        .alert(isPresented: .init(
            get: { appState.lastError != nil },
            set: { if !$0 { appState.lastError = nil } }
        )) {
            Alert(
                title: Text("Error"),
                message: Text(appState.lastError?.errorDescription ?? "An unknown error occurred"),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

#Preview {
    NoteView(appState: .emptyMock())
}
