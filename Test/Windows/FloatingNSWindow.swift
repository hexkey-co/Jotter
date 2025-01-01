//
//  FloatingNSWindow.swift
//  Test
//
//  Created by José Duarte on 29/12/2024.
//

import Cocoa
import Combine

// By default, borderless windows are not interactible,
// to make them interactive, `canBecomeKey` and `canBecomeMain` must be set to `true`.
//
// To use this class, just replace initializations of `NSWindow(...)` with `FloatingNSWindow(...)`
class FloatingNSWindow: NSWindow {
    private let fadeOutTiming: TimeInterval = 0.25
    
    override var canBecomeKey: Bool {
        return true
    }
    
    override var canBecomeMain: Bool {
        return true
    }
    
    func showInCenterScreen() {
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
        NSAnimationContext.runAnimationGroup { context in
            context.duration = fadeOutTiming
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            self.animator().alphaValue = 0
        } completionHandler: {
            self.orderOut(nil)
            self.alphaValue = 1
        }
    }
}
