//
//  AppDelegate.swift
//  Jotter
//
//  Created by José Duarte on 29/12/2024.
//

import AppKit
import Carbon
import Cocoa
import SwiftUI
import KeyboardShortcuts
import UniformTypeIdentifiers

// Configuration for export menu items
private struct ExportConfig {
    let format: SupportedExtensions
    let interval: ExportTimeInterval?
}

class AppDelegate: NSObject, NSApplicationDelegate {
    // MARK: - Class Variables

    var windowManager: WindowManager!

    /// The menu bar item
    var statusItem: NSStatusItem?

    /// The local event monitor, handles shortcuts such as Cmd+↩ and Esc
    var localEventMonitor: Any?

    var appState: AppState = .init()

    var customIntervalWindow: CustomIntervalWindow?

    // MARK: - App Lifecycle

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        setupMainMenu()
        statusItem = setupStatusItem()

        windowManager = WindowManager(
            noteWindow: NoteWindow(self.appState),
            historyWindow: HistoryWindow(self.appState),
            settingsWindow: SettingsWindow(self.appState),
            quickRecallWindow: QuickRecallWindow(self.appState),
            appState: self.appState
        )

        localEventMonitor = setupLocalEventMonitor()

        // Strong capture of self is intentional and safe:
        // - AppDelegate lives for the entire app lifetime
        // - KeyboardShortcuts.onKeyDown() stores the closure globally
        // - No retain cycle: closure → AppDelegate (but AppDelegate doesn't retain the closure)
        // - Using [weak self] would cause unnecessary nil checks since AppDelegate never deallocates
        KeyboardShortcuts.onKeyDown(for: .showNotes) { [self] in
            self.windowManager.showNoteWindow()
        }

        KeyboardShortcuts.onKeyDown(for: .quickRecall) { [self] in
            self.windowManager.showQuickRecallWindow()
        }

        KeyboardShortcuts.onKeyDown(for: .showHistory) { [self] in
            self.windowManager.showHistoryWindow()
        }
    }

    func applicationWillTerminate(_ aNotification: Notification) {
        // NOTE: not entirely sure this is needed here, but being a good citizen is free
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
        }
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    // MARK: - Other methods

    /// Sets up the main menu bar with standard editing commands
    ///
    /// Creates an Edit menu with standard macOS editing shortcuts (copy, paste, cut, select all, undo).
    /// These menu items enable the corresponding keyboard shortcuts (Cmd+V, Cmd+C, etc.) to work
    /// in text fields throughout the application, including the SwiftUI TextEditor in NoteWindow.
    func setupMainMenu() {
        let mainMenu = NSMenu()

        // Edit menu
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))

        let editMenuItem = NSMenuItem()
        editMenuItem.title = "Edit"
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }

    func setupLocalEventMonitor() -> Any? {
        return NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] (event: NSEvent) -> NSEvent? in
            // Right now all the branches use `self` so this is ok,
            // but may stop being ok in the future!
            guard let self else {
                return event
            }

            // Extract the device independent flags — i.e. Cmd, Shift, etc
            let modifierFlags = event.modifierFlags.intersection(
                NSEvent.ModifierFlags.deviceIndependentFlagsMask
            )

            // When `Esc` is pressed, turn off the window, don't save the state
            if modifierFlags.isEmpty && event.characters?.first == KeyEquivalent.escape.character {
                // Alerts and panels handle Esc themselves
                return self.windowManager.closeCurrentWindow() ? nil : event
            }

            return event
        }
    }

    func setupStatusItem() -> NSStatusItem {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        // Setup the button, icon, description, etc
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "magazine", accessibilityDescription: "Menu Bar Icon")
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show", action: #selector(showNoteWindow), keyEquivalent: "n"))
        menu.addItem(NSMenuItem(title: "History", action: #selector(showHistoryWindow), keyEquivalent: "h"))
        menu.addItem(NSMenuItem(title: "Settings", action: #selector(showSettingsWindow), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())

        let exportSubmenu = NSMenu()

        // Helper to create export menu items
        func createExportItem(title: String, format: SupportedExtensions, interval: ExportTimeInterval?) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: #selector(handleExport(_:)), keyEquivalent: "")
            item.representedObject = ExportConfig(format: format, interval: interval)
            return item
        }

        // JSON submenu
        let jsonSubmenu = NSMenu()
        jsonSubmenu.addItem(createExportItem(title: "All Time", format: .json, interval: .allTime))
        jsonSubmenu.addItem(createExportItem(title: "Last 24 Hours", format: .json, interval: .last24Hours))
        jsonSubmenu.addItem(createExportItem(title: "Yesterday", format: .json, interval: .yesterday))
        jsonSubmenu.addItem(createExportItem(title: "Last 7 Days", format: .json, interval: .last7Days))
        jsonSubmenu.addItem(createExportItem(title: "Custom...", format: .json, interval: nil))
        let jsonMenuItem = NSMenuItem(title: "as .json", action: nil, keyEquivalent: "")
        jsonMenuItem.submenu = jsonSubmenu
        exportSubmenu.addItem(jsonMenuItem)

        // TXT submenu
        let txtSubmenu = NSMenu()
        txtSubmenu.addItem(createExportItem(title: "All Time", format: .txt, interval: .allTime))
        txtSubmenu.addItem(createExportItem(title: "Last 24 Hours", format: .txt, interval: .last24Hours))
        txtSubmenu.addItem(createExportItem(title: "Yesterday", format: .txt, interval: .yesterday))
        txtSubmenu.addItem(createExportItem(title: "Last 7 Days", format: .txt, interval: .last7Days))
        txtSubmenu.addItem(createExportItem(title: "Custom...", format: .txt, interval: nil))
        let txtMenuItem = NSMenuItem(title: "as .txt", action: nil, keyEquivalent: "")
        txtMenuItem.submenu = txtSubmenu
        exportSubmenu.addItem(txtMenuItem)

        let exportMenuItem = NSMenuItem(title: "Export History", action: nil, keyEquivalent: "")
        exportMenuItem.submenu = exportSubmenu
        menu.addItem(exportMenuItem)

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu

        return statusItem
    }


    // MARK: - Menu

    @objc func showNoteWindow() {
        windowManager.showNoteWindow()
    }

    @objc func showHistoryWindow() {
        windowManager.showHistoryWindow()
    }
    
    @objc func showSettingsWindow() {
        windowManager.showSettingsWindow()
    }

    // MARK: - Export Handling

    @objc func handleExport(_ sender: NSMenuItem) {
        guard let config = sender.representedObject as? ExportConfig else { return }

        if let interval = config.interval {
            // Direct export with predefined interval
            appState.exportData(format: config.format, interval: interval)
        } else {
            // Show custom interval window
            customIntervalWindow?.close()
            customIntervalWindow = nil

            let window = CustomIntervalWindow(
                appState: appState,
                format: config.format,
                onExport: { [weak self] from, to in
                    self?.appState.exportData(format: config.format, interval: .custom(from: from, to: to))
                    self?.customIntervalWindow?.close()
                },
                onClose: { [weak self] in
                    self?.customIntervalWindow = nil
                }
            )
            customIntervalWindow = window
            window.makeKeyAndOrderFront(nil)
        }
    }

    @objc func quit() {
        NSApplication.shared.terminate(nil)
    }
}
