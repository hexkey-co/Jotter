//
//  AppDelegate.swift
//  Test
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
private class ExportConfig {
    let format: SupportedExtensions
    let interval: ExportTimeInterval?

    init(format: SupportedExtensions, interval: ExportTimeInterval?) {
        self.format = format
        self.interval = interval
    }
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
        statusItem = setupStatusItem()
        
        windowManager = WindowManager(
            noteWindow: NoteWindow(self.appState),
            historyWindow: HistoryWindow(self.appState),
            settingsWindow: SettingsWindow(self.appState)
        )
        
        localEventMonitor = setupLocalEventMonitor()
        
        // Strong bound on self is ok since the AppDelegate has the lifetime of the app
        KeyboardShortcuts.onKeyDown(for: .showNotes) { [self] in
            self.windowManager.showNoteWindow()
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
    
    func setupLocalEventMonitor() -> Any? {
        // TODO: shortcuts are now broken since some of these belong with a specific window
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
                self.windowManager.closeCurrentWindow()
                return nil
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

        // Make the button pop a menu with the following entries
        // TODO: move this into a proper class that separates the methods, for example:
        //
        // class TrackerStatusItemMenu: NSMenu {
        //     func init() {
        //         self.addItem(...)
        //     }
        //
        //     @objc func quit() { ... }
        // }
        //
        let menu = NSMenu()
        // TODO: fix keyEquivalents
        menu.addItem(NSMenuItem(title: "Show", action: #selector(showNoteWindow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "History", action: #selector(showHistoryWindow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings", action: #selector(showSettingsWindow), keyEquivalent: ""))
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
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: ""))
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
