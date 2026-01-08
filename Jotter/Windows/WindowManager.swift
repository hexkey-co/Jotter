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
        if noteWindow.isKeyWindow {
            let origin = noteWindow.frame.origin
            noteWindowLocationX = origin.x
            noteWindowLocationY = origin.y

            noteWindow.orderOut(nil)
            return
        }
        if historyWindow.isKeyWindow {
            historyWindow.orderOut(nil)
            return
        }
        if settingsWindow.isKeyWindow {
            settingsWindow.orderOut(nil)
            return
        }
        if quickRecallWindow.isKeyWindow {
            quickRecallWindow.orderOut(nil)
            return
        }
    }
}
