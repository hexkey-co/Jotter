//
//  WindowManager.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine

class WindowManager {
    private let noteWindow: NoteWindow
    private let historyWindow: HistoryWindow
    private let settingsWindow: SettingsWindow
    
    init(
        noteWindow: NoteWindow,
        historyWindow: HistoryWindow,
        settingsWindow: SettingsWindow
    ) {
        self.noteWindow = noteWindow
        self.historyWindow = historyWindow
        self.settingsWindow = settingsWindow
    }
    
    @objc func showNoteWindow() {
        if historyWindow.isVisible {
            historyWindow.fadeOut()
        }
        if settingsWindow.isVisible {
            settingsWindow.fadeOut()
        }
        noteWindow.showInCenterScreen()
    }
    
    @objc func showHistoryWindow() {
        if noteWindow.isVisible {
            noteWindow.fadeOut()
        }
        if settingsWindow.isVisible {
            settingsWindow.fadeOut()
        }
        historyWindow.showInCenterScreen()
    }
    
    @objc func showSettingsWindow() {
        settingsWindow.showInCenterScreen()
    }
    
    @objc func softCloseNoteWindow() {
        if noteWindow.isVisible {
            noteWindow.fadeOut()
        }
    }
    
    @objc func softCloseHistoryWindow() {
        if historyWindow.isVisible {
            historyWindow.fadeOut()
        }
    }
    
    @objc func softCloseCurrentWindow() {
        softCloseNoteWindow()
        softCloseHistoryWindow()
    }
}
