//
//  KeyboardShortcuts++.swift
//  Jotter
//
//  Created by José Duarte on 12/01/2025.
//

import KeyboardShortcuts

// Ç key (rawValue: 41) - Portuguese keyboard layout support
//
// LIMITATION: The KeyboardShortcuts library recorder uses TISCopyCurrentASCIICapableKeyboardLayoutInputSource()
// which only recognizes ASCII-capable keys. This means:
// - The Ç key works perfectly when set programmatically (as default below)
// - If a user clears this shortcut, they CANNOT rebind to Ç through the recorder UI
// - Only standard ASCII keys (A-Z, 0-9, etc.) can be manually assigned
//
// Related: This is a known limitation of keyboard shortcut libraries on macOS that use Carbon APIs
// See: https://github.com/sindresorhus/KeyboardShortcuts/issues
fileprivate let Ç_KEY = KeyboardShortcuts.Key(rawValue: 41)

extension KeyboardShortcuts.Name {
    static let showNotes = Self("showNotes", default: .init(Ç_KEY, modifiers: [.command, .shift]))
    static let quickRecall = Self("quickRecall", default: .init(.r, modifiers: [.command, .shift]))
    static let showHistory = Self("showHistory", default: .init(.h, modifiers: [.command, .shift]))
}
