//
//  HistoryWindow.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import AppKit
import Foundation
import SwiftUI

class SettingsWindow: NSWindow {
    private let FRAME_AUTOSAVE_NAME = "TrackerSettingsWindow"
    
    @Published private var appState: AppState
    private var settingsView: SettingsView
    
    init(_ appState: AppState) {
        self.appState = appState
        self.settingsView = SettingsView(appState: appState)
        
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
        
        self.isOpaque = false
        self.backgroundColor = NSColor.windowBackgroundColor
        // Show up on top of other apps
        self.level = .floating
        self.collectionBehavior = .moveToActiveSpace
        // Can be dragged by "picking up" the background
        self.isMovableByWindowBackground = true
        // Closing the window does not close the app
        self.isReleasedWhenClosed = false
        self.setFrameAutosaveName(self.FRAME_AUTOSAVE_NAME)
        self.contentView = NSHostingView(rootView: self.settingsView)
        
        self.minSize = NSSize(width: 400, height: 400)
        self.maxSize = NSSize(width: 1200, height: 1200)
    }
}
