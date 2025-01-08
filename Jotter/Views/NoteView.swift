//
//  NoteView.swift
//  Test
//
//  Created by José Duarte on 29/12/2024.
//

import SwiftUI
import RichTextKit

struct NoteView: View {

    // Even though it's a bit overkill, we receive full appState
    // this makes things easier, saving shouldn't be implemented here
    // the main use for this is to update the note string HERE
    // instead of doing some weird shenanigans with state somewhere else
    @StateObject var appState: AppState

    let dateFormatter = {
        var formatter = DateFormatter()
        formatter.dateFormat = "HH:mm, yyyy-MM-dd"
        return formatter
    }()
    
    let username = NSUserName()
    
    @State private var windowOffset: CGSize = .zero
    @State private var lastDragPosition: CGSize = .zero
    
    var body: some View {
        VStack {
             TextEditor(text: $appState.noteContent)
                     .scrollIndicators(.never)
                     .padding(.bottom)
                     .font(.init(appState.noteFont.wrappedValue as CTFont))
            
            Text("\(username) ~ \(dateFormatter.string(from: Date()))")
                .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        }
        .padding()
        // Hack to make the tight borders of the editor not look actually tight
        .background(Color(nsColor: NSColor.textBackgroundColor))
        .clipShape(.rect(cornerRadius: 8.0))
    }
}

#Preview {
    NoteView(appState: .init())
}
