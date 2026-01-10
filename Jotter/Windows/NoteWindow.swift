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
    
    /// Handles keyboard shortcuts for the note window
    /// - Parameter event: The keyboard event to process
    /// - Returns: `true` if the event was handled, `false` otherwise
    ///
    /// This method intercepts keyboard events to:
    /// 1. Allow standard text editing shortcuts (Cmd+V, Cmd+C, Cmd+X, Cmd+A, Cmd+Z) to pass through to the TextEditor
    /// 2. Handle the custom Cmd+Return shortcut to save and close the window
    ///
    /// Standard text editing shortcuts must be explicitly allowed through because `performKeyEquivalent`
    /// intercepts all keyboard events before they reach the SwiftUI TextEditor. Without this check,
    /// copy, paste, cut, and other essential editing commands would not work.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifierFlags = event.modifierFlags.intersection(NSEvent.ModifierFlags.deviceIndependentFlagsMask)

        // Allow standard text editing shortcuts to pass through to the TextEditor
        if modifierFlags.contains(.command), let characters = event.characters {
            let standardEditingCommands = ["v", "c", "x", "a", "z"]
            if standardEditingCommands.contains(characters.lowercased()) {
                return super.performKeyEquivalent(with: event)
            }
        }

        // When `Cmd+Return` is pressed, save the state and close the window
        if modifierFlags.contains(.command) && event.characters == "\r" {
            appState.saveNoteContent()
            self.orderOut(nil)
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

