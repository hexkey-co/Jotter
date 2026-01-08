//
//  WindowManager.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine
import SwiftUI

class WindowManager {

    private let noteWindow: NoteWindow
    private let historyWindow: HistoryWindow
    private let settingsWindow: SettingsWindow
    private let quickRecallWindow: QuickRecallWindow
    private let appState: AppState

    /// Windows that use standard close behavior (excludes noteWindow which has special position-saving logic)
    private var standardWindows: [NSWindow] {
        [historyWindow, settingsWindow, quickRecallWindow]
    }

    @AppStorage("noteWindowLocationX") private var noteWindowLocationX: Double = .nan
    @AppStorage("noteWindowLocationY") private var noteWindowLocationY: Double = .nan

    init(
        noteWindow: NoteWindow,
        historyWindow: HistoryWindow,
        settingsWindow: SettingsWindow,
        quickRecallWindow: QuickRecallWindow,
        appState: AppState
    ) {
        self.noteWindow = noteWindow
        self.historyWindow = historyWindow
        self.settingsWindow = settingsWindow
        self.quickRecallWindow = quickRecallWindow
        self.appState = appState
    }

    @objc func showNoteWindow() {
        noteWindow.safeShowWindow()
    }

    @objc func showHistoryWindow() {
        historyWindow.safeShowWindow()
    }

    @objc func showSettingsWindow() {
        settingsWindow.safeShowWindow()
    }

    @objc func showQuickRecallWindow() {
        appState.fetchQuickRecallNotes()
        quickRecallWindow.safeShowWindow()
    }

    @objc func closeCurrentWindow() {
        // Special handling for note window to save position
        if noteWindow.isKeyWindow {
            let origin = noteWindow.frame.origin
            noteWindowLocationX = origin.x
            noteWindowLocationY = origin.y
            noteWindow.orderOut(nil)
            return
        }

        // Close any other key window
        if let keyWindow = standardWindows.first(where: { $0.isKeyWindow }) {
            keyWindow.orderOut(nil)
        }
    }
}
