//
//  HistoryWindow.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import AppKit
import Foundation
import SwiftUI

class HistoryWindow: NSWindow, NSWindowDelegate {
    private let FRAME_AUTOSAVE_NAME = "TrackerHistoryWindow"
    
    @Published private var appState: AppState
    private var historyView: HistoryView
    
    init(_ appState: AppState) {
        self.appState = appState
        self.historyView = HistoryView(appState: appState)
        
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 400),
                   // No title bar
                   styleMask: [
                       .titled,
                       .resizable,
                       .closable,
                       .fullSizeContentView,
                   ],
                   backing: .buffered,
                   defer: false)
        
        self.title = "\(APP_NAME) — History"
        
        self.isOpaque = false
        
        // While the windowBackgroundColor is grey,
        // controlBackgroundColor is the same color as the List that will replace the "empty view"
        self.backgroundColor = NSColor.controlBackgroundColor
        
        // Show up on top of other apps
        self.level = .floating
        self.collectionBehavior = .moveToActiveSpace
        // Can be dragged by "picking up" the background
        self.isMovableByWindowBackground = true
        // Closing the window does not close the app
        self.isReleasedWhenClosed = false
        self.setFrameAutosaveName(self.FRAME_AUTOSAVE_NAME)
        self.contentView = NSHostingView(rootView: self.historyView)
        
        self.delegate = self
    }
    
    // Delegate method to constrain the window size
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        let minSize = NSSize(width: 400, height: 400)
        let maxSize = NSSize(width: 600, height: 800)

        let constrainedWidth = max(min(frameSize.width, maxSize.width), minSize.width)
        let constrainedHeight = max(min(frameSize.height, maxSize.height), minSize.height)

        return NSSize(width: constrainedWidth, height: constrainedHeight)
    }
}
