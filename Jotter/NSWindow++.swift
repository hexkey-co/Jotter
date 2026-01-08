//
//  NSWindow++.swift
//  Jotter
//
//  Created by José Duarte on 05/01/2025.
//

import AppKit
import Cocoa
import SwiftUI

extension NSWindow {
    /// Safely shows the window, repositioning to center if out of screen bounds.
    ///
    /// This method checks if the window is fully visible on the main screen.
    /// If any part of the window is off-screen, it centers the window on the screen.
    /// Then makes the window key, orders it front, and activates the application.
    func safeShowWindow() {
        if let screen = NSScreen.main {
            let visibleFrame = screen.visibleFrame
            let windowMaxX = self.frame.origin.x + self.frame.width
            let windowMaxY = self.frame.origin.y + self.frame.height

            // Check if the window is partially out of the visible screen area
            if
                self.frame.origin.x < visibleFrame.origin.x ||
                self.frame.origin.y < visibleFrame.origin.y ||
                windowMaxX > visibleFrame.maxX ||
                windowMaxY > visibleFrame.maxY
            {
                // Center window in visible frame (excludes menu bar and dock)
                let centerX = visibleFrame.midX - self.frame.width / 2
                let centerY = visibleFrame.midY - self.frame.height / 2

                self.setFrameOrigin(NSPoint(x: centerX, y: centerY))
            }
        }
        self.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }
}
