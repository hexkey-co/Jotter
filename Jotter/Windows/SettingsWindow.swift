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
        
        super.init(contentRect: NSRect(x: 0, y: 0, width: 500, height: 100),
                   styleMask: [
                       .titled,
                       .closable,
                       .fullSizeContentView,
                   ],
                   backing: .buffered,
                   defer: false)

        self.title = "\(APP_NAME) — Settings"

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

        let hostingView = NSHostingView(rootView: self.settingsView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        self.contentView = hostingView

        // Let the window size itself to fit the content
        self.setContentSize(hostingView.fittingSize)

        self.minSize = WindowSizeConstraints.settings.minSize
        self.maxSize = WindowSizeConstraints.settings.maxSize
    }
}
