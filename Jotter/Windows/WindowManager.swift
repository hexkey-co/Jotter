//
//  WindowManager.swift
//  Test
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
        noteWindow.safeShowWindow()
    }
    
    @objc func showHistoryWindow() {
        historyWindow.safeShowWindow()
    }
    
    @objc func showSettingsWindow() {
        settingsWindow.safeShowWindow()
    }
    
    @objc func closeCurrentWindow() {
        if noteWindow.isKeyWindow {
            @AppStorage("noteWindowLocationX") var noteWindowLocationX: Double = .nan
            @AppStorage("noteWindowLocationY") var noteWindowLocationY: Double = .nan
            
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
        
    }
}
