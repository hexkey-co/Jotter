//
//  HistoryWindow.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import AppKit
import Foundation
import SwiftUI

class HistoryWindow: FloatingNSWindow {
    private let FRAME_AUTOSAVE_NAME = "TrackerHistoryWindow"
    
    @Published private var appState: AppState
    
    private var historyView: HistoryView
    
    init(_ appState: AppState) {
        self.appState = appState
        self.historyView = HistoryView(appState: appState)
        
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 400),
                   // No title bar
                   styleMask: [.borderless, .fullSizeContentView],
                   backing: .buffered,
                   defer: false)
        
        self.isOpaque = false
        self.backgroundColor = NSColor.clear
        // Show up on top of other apps
        self.level = .floating
        self.collectionBehavior = .moveToActiveSpace
        // Can be dragged by "picking up" the background
        self.isMovableByWindowBackground = true
        // Closing the window does not close the app
        self.isReleasedWhenClosed = false
        self.setFrameAutosaveName(self.FRAME_AUTOSAVE_NAME)
        self.contentView = Hack(rootView: self.historyView)
        
        
    }
}


class Hack<Content>: NSHostingView<Content> where Content: View {
    override func hitTest(_ point: NSPoint) -> NSView? {
        return self
    }
}
