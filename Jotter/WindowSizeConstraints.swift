//
//  WindowSizeConstraints.swift
//  Jotter
//
//  Created by Claude Code on 13/01/2025.
//

import AppKit

/// Defines minimum and maximum size constraints for application windows
struct WindowSizeConstraints {
    let minWidth: CGFloat
    let minHeight: CGFloat
    let maxWidth: CGFloat
    let maxHeight: CGFloat

    var minSize: NSSize {
        NSSize(width: minWidth, height: minHeight)
    }

    var maxSize: NSSize {
        NSSize(width: maxWidth, height: maxHeight)
    }

    /// Constrains a given size to fall within the defined min/max bounds
    func constrain(_ size: NSSize) -> NSSize {
        let constrainedWidth = max(min(size.width, maxWidth), minWidth)
        let constrainedHeight = max(min(size.height, maxHeight), minHeight)
        return NSSize(width: constrainedWidth, height: constrainedHeight)
    }

    // MARK: - Predefined Constraints

    static let note = WindowSizeConstraints(minWidth: 300, minHeight: 100, maxWidth: 1000, maxHeight: 800)
    static let history = WindowSizeConstraints(minWidth: 200, minHeight: 400, maxWidth: 1000, maxHeight: 800)
    static let quickRecall = WindowSizeConstraints(minWidth: 200, minHeight: 200, maxWidth: 1000, maxHeight: 800)
    static let settings = WindowSizeConstraints(minWidth: 500, minHeight: 100, maxWidth: 800, maxHeight: 1200)
}
