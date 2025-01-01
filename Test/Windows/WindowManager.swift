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
    
    init(noteWindow: NoteWindow, historyWindow: HistoryWindow) {
        self.noteWindow = noteWindow
        self.historyWindow = historyWindow
    }
    
    @objc func showNoteWindow() {
        if historyWindow.isVisible {
            historyWindow.fadeOut()
        }
        noteWindow.showInCenterScreen()
    }
    
    @objc func showHistoryWindow() {
        if noteWindow.isVisible {
            noteWindow.fadeOut()
        }
        historyWindow.showInCenterScreen()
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
