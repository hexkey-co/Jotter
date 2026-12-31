//
//  WindowManager.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine
import SwiftUI

/// Manages all application windows (note, history, settings, quick recall).
///
/// Provides centralized window visibility control and lifecycle management.
/// All windows use automatic frame persistence via `setFrameAutosaveName()`.
class WindowManager {

    private let noteWindow: NoteWindow
    private let historyWindow: HistoryWindow
    private let settingsWindow: SettingsWindow
    private let quickRecallWindow: QuickRecallWindow
    private let appState: AppState

    /// All managed windows
    private var allWindows: [NSWindow] {
        [noteWindow, historyWindow, settingsWindow, quickRecallWindow]
    }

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

    /// Hides the managed window that is currently key.
    ///
    /// - Returns: `false` if another window is key, such as an alert or a save panel
    func closeCurrentWindow() -> Bool {
        guard let keyWindow = allWindows.first(where: { $0.isKeyWindow }) else { return false }
        keyWindow.orderOut(nil)
        return true
    }
}
