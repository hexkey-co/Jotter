//
//  NoteWindow.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import AppKit
import Foundation
import SwiftUI

class NoteWindow: FloatingNSWindow {
    private let FRAME_AUTOSAVE_NAME = "TrackerNoteWindow"
    
    @Published private var appState: AppState
    
    private var noteView: NoteView
    
    init(_ appState: AppState) {
        self.appState = appState
        self.noteView = NoteView(appState: appState)
        
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 400),
                   // No title bar
                   styleMask: [.borderless, .fullSizeContentView, .resizable],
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
        self.contentView = NSHostingView(rootView: self.noteView)
        
        self.minSize = NSSize(width: 400, height: 400)
        self.maxSize = NSSize(width: 1200, height: 1200)
    }
    
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifierFlags = event.modifierFlags.intersection(NSEvent.ModifierFlags.deviceIndependentFlagsMask)
        // When `Cmd+Return` is pressed, save the state, turn off the window
        if modifierFlags.contains(.command) && event.characters == "\r" {
            appState.saveNoteContent()
            self.orderOut(nil)
            // Returning true means the keys were handled,
            // if this returns false, the droplet sound plays
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

