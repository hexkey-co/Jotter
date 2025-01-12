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
        noteWindow.showInCenterScreen()
    }
    
    @objc func showHistoryWindow() {
        historyWindow.showInCenterScreen()
    }
    
    @objc func showSettingsWindow() {
        settingsWindow.showInCenterScreen()
    }
    
    @objc func closeCurrentWindow() {
        if noteWindow.isKeyWindow {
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
        
    }
}
