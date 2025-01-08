//
//  NSWindow++.swift
//  Test
//
//  Created by José Duarte on 05/01/2025.
//

import Cocoa
import AppKit

let FADE_OUT_ENABLED = false

extension NSWindow {
    func showInCenterScreen() {
        // TODO: make it show up where it last closed and only center by default
        if let screen = NSScreen.main {
            // Origin (for both screen and window) is bottom left, growing upwards and to the right
            // Add half of the screen size - half of the window size to center
            let centerX = screen.frame.origin.x + screen.frame.width / 2 - self.frame.width / 2
            let centerY = screen.frame.origin.y + screen.frame.height / 2 - self.frame.height / 2
            self.setFrameOrigin(NSPoint(x: centerX, y: centerY))
        }
        self.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
    }
    
    func fadeOut() {
        if FADE_OUT_ENABLED {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                self.animator().alphaValue = 0
            } completionHandler: {
                self.orderOut(nil)
                self.alphaValue = 1
            }
        } else {
            self.orderOut(nil)
        }
    }
}
