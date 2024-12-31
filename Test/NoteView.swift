//
//  NoteView.swift
//  Test
//
//  Created by José Duarte on 29/12/2024.
//

import SwiftUI

struct NoteView: View {
    @State private var noteContents: String = .init()

    let dateFormatter = {
        var formatter = DateFormatter()
        formatter.dateFormat = "HH:mm, yyyy-MM-dd"
        return formatter
    }()
    
    let username = NSUserName()
    
    var body: some View {
        VStack {
                TextEditor(text: $noteContents)
                    .scrollIndicators(.never)
                    .padding(.bottom)
                    .font(.system(size: 16.0))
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
    NoteView()
}
