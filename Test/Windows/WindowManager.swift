//
//  WindowManager.swift
//  Test
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation

class WindowManager {
    enum ActiveWindow {
        case note
        case history
        case none
    }
    
    var activeWindow: ActiveWindow = .none
    
    let noteWindow: NoteWindow
    let historyWindow: HistoryWindow
    
    init(noteWindow: NoteWindow, historyWindow: HistoryWindow) {
        self.noteWindow = noteWindow
        self.historyWindow = historyWindow
    }
    
    @objc func showNoteWindow() {
        switch activeWindow {
        case .note:
            return
        case .history:
            historyWindow.orderOut(nil)
        case .none:
            break
        }
        noteWindow.showInCenterScreen()
        activeWindow = .note
    }
    
    @objc func showHistoryWindow() {
        switch activeWindow {
        case .note:
            noteWindow.orderOut(nil)
        case .history:
            return
        case .none:
            break
        }
        historyWindow.showInCenterScreen()
        activeWindow = .history
    }
    
    @objc func softCloseNoteWindow() {
        switch activeWindow {
        case .note:
            noteWindow.orderOut(nil)
        default:
            // TODO: add warning
            break
        }
        activeWindow = .none
    }
    
    @objc func softCloseHistoryWindow() {
        switch activeWindow {
        case .history:
            historyWindow.orderOut(nil)
        default:
            // TODO: add warning
            break
        }
        activeWindow = .none
    }
    
    @objc func softCloseCurrentWindow() {
        switch activeWindow {
        case .note:
            noteWindow.orderOut(nil)
        case .history:
            historyWindow.orderOut(nil)
        case .none:
            break
        }
        activeWindow = .none
    }
}
