//
//  QuickRecallWindow.swift
//  Jotter
//
//  Created by José Duarte on 07/01/2025.
//

import AppKit
import Foundation
import SwiftUI

class QuickRecallWindow: FloatingNSWindow, NSWindowDelegate {
    private let FRAME_AUTOSAVE_NAME = "QuickRecallWindow"

    @Published private var appState: AppState
    private var quickRecallView: QuickRecallView

    init(_ appState: AppState) {
        self.appState = appState
        self.quickRecallView = QuickRecallView(appState: appState)

        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 400),
                   styleMask: [
                       .borderless,
                       .fullSizeContentView,
                       .resizable,
                   ],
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

        // Persist window position between app restarts
        self.setFrameAutosaveName(self.FRAME_AUTOSAVE_NAME)

        self.contentView = NSHostingView(rootView: self.quickRecallView)

        self.delegate = self

        // Center window on first launch (when no saved frame exists)
        if !self.setFrameUsingName(self.FRAME_AUTOSAVE_NAME) {
            self.center()
        }
    }

    // Delegate method to constrain the window size
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        let minSize = NSSize(width: 400, height: 200)
        let maxSize = NSSize(width: 600, height: 800)

        let constrainedWidth = max(min(frameSize.width, maxSize.width), minSize.width)
        let constrainedHeight = max(min(frameSize.height, maxSize.height), minSize.height)

        return NSSize(width: constrainedWidth, height: constrainedHeight)
    }

    // Auto-dismiss when window loses focus
    func windowDidResignKey(_ notification: Notification) {
        self.orderOut(nil)
    }
}
