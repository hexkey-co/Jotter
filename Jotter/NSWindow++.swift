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
            let windowEndX = self.frame.origin.x + self.frame.width
            let windowEndY = self.frame.origin.y + self.frame.height
            let screenEndX = screen.frame.origin.x + screen.frame.width
            let screenEndY = screen.frame.origin.y + screen.frame.height

            // Check if the window is partially out of the screen and move it back to the center
            // NOTE: we could also pop it just into place, but this feels like a better preset
            // we could also do just only if a given percentage of the window is out of view
            if
                self.frame.origin.x < screen.frame.origin.x ||
                self.frame.origin.y < screen.frame.origin.y ||
                windowEndX > screenEndX ||
                windowEndY > screenEndY
            {
                // Origin (for both screen and window) is bottom left, growing upwards and to the right
                // Add half of the screen size - half of the window size to center
                let centerX = screen.frame.origin.x + screen.frame.width / 2 - self.frame.width / 2
                let centerY = screen.frame.origin.y + screen.frame.height / 2 - self.frame.height / 2

                self.setFrameOrigin(NSPoint(x: centerX, y: centerY))
            }
        }
        self.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }
}
