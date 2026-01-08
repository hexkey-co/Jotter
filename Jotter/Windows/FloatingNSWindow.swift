//
//  FloatingNSWindow.swift
//  Jotter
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
    override var canBecomeKey: Bool {
        return true
    }
    
    override var canBecomeMain: Bool {
        return true
    }
}
