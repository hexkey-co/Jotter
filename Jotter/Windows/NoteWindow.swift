//
//  NoteWindow.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import AppKit
import Foundation
import SwiftUI

class NoteWindow: FloatingNSWindow, NSWindowDelegate {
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
        
        self.delegate = self
    }
    
    /// Handles custom keyboard shortcuts for the note window
    /// - Parameter event: The keyboard event to process
    /// - Returns: `true` if the event was handled, `false` otherwise
    ///
    /// Handles the custom Cmd+Return shortcut to save and close the window.
    /// Standard text editing shortcuts (Cmd+V, Cmd+C, Cmd+X, Cmd+A, Cmd+Z) are handled
    /// by the Edit menu configured in AppDelegate.setupMainMenu().
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifierFlags = event.modifierFlags.intersection(NSEvent.ModifierFlags.deviceIndependentFlagsMask)

        // When `Cmd+Return` is pressed, save the state and close the window
        if modifierFlags.contains(.command) && event.characters == "\r" {
            // Stay open on failure, so the text and the error stay visible
            if appState.saveNoteContent() {
                self.orderOut(nil)
            }
            // Returning true means the keys were handled,
            // if this returns false, the droplet sound plays
            return true
        }

        return super.performKeyEquivalent(with: event)
    }
    
    // Delegate method to constrain the window size
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        return WindowSizeConstraints.note.constrain(frameSize)
    }
}

