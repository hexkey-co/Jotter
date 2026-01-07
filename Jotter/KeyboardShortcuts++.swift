//
//  KeyboardShortcuts++.swift
//  Jotter
//
//  Created by José Duarte on 12/01/2025.
//

import KeyboardShortcuts

fileprivate let Ç_KEY = KeyboardShortcuts.Key(rawValue: 41)

extension KeyboardShortcuts.Name {
    static let showNotes = Self("showNotes", default: .init(Ç_KEY, modifiers: [.command, .shift]))
    static let quickRecall = Self("quickRecall", default: .init(.r, modifiers: [.command, .shift]))
}
