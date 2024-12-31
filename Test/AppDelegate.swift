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
import HotKey

class AppDelegate: NSObject, NSApplicationDelegate {
    // MARK: - Class Variables

    /// The application window
    var window: NSWindow?

    /// The menu bar item
    var statusItem: NSStatusItem?

    /// The local event monitor, handles shortcuts such as Cmd+↩ and Esc
    var localEventMonitor: Any?

    /// The global event monitor, handles shortcuts such as Cmd+Shift+ç
    var globalEventMonitor: Any?
    
    /// Hotkey handler
    ///
    /// Comes after a lot of struggle to get global shortcuts working
    /// https://developer.apple.com/forums/thread/707680?answerId=716892022#716892022
    /// https://developer.apple.com/documentation/coregraphics/cgevent/1454426-tapcreate
    /// https://stackoverflow.com/a/55617464/28296770
    /// https://medium.com/@avaidyam/building-a-better-registereventhotkey-900afd68f11f
    var showAppHotKey: HotKey!

    // MARK: - App State

    @State var noteContents: String = .init()
    @State var noteHistory: [String] = .init()

    // MARK: - App Lifecycle

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        statusItem = setupStatusItem()
        window = setupFloatingWindow()
        localEventMonitor = setupLocalEventMonitor()
        
        showAppHotKey = HotKey(key: .init(carbonKeyCode: 41 /* ç */)!, modifiers: [.shift, .command])
        showAppHotKey.keyDownHandler = {
            self.showWindowIfPossible()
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

            // When `Cmd+Return` is pressed, save the state, turn off the window
            if modifierFlags == .command && event.characters == "\r" {
                // TODO: save the note
                self.closeWindowIfPossible()
                return nil
            }

            // When `Esc` is pressed, turn off the window, don't save the state
            if modifierFlags.isEmpty && event.characters?.first == KeyEquivalent.escape.character {
                self.closeWindowIfPossible()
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
        menu.addItem(NSMenuItem(title: "Toggle", action: #selector(toggleWindow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "History", action: #selector(showHistory), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu

        return statusItem
    }

    func setupFloatingWindow() -> FloatingNSWindow {
        let floatingWindow = FloatingNSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 400),
            // No title bar
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        floatingWindow.isOpaque = false
        floatingWindow.backgroundColor = NSColor.clear
        // Show up on top of other apps
        floatingWindow.level = .floating
        floatingWindow.collectionBehavior = .moveToActiveSpace
        // Can be dragged by "picking up" the background
        floatingWindow.isMovableByWindowBackground = true
        // Closing the window does not close the app
        floatingWindow.isReleasedWhenClosed = false
        floatingWindow.setFrameAutosaveName("TrackerFloatingPanel")
        floatingWindow.contentView = NSHostingView(rootView: NoteView())

        return floatingWindow
    }
    
    func closeWindowIfPossible() {
        guard let window = window else { return }
        if window.isVisible {
            window.orderOut(nil)
        }
    }
    
    func showWindowIfPossible() {
        guard let window = window else { return }
        if !window.isVisible {
            if let screen = NSScreen.main {
                // Origin (for both screen and window) is bottom left, growing upwards and to the right
                // Add half of the screen size - half of the window size to center
                let centerX = screen.frame.origin.x + screen.frame.width / 2 - window.frame.width / 2
                let centerY = screen.frame.origin.y + screen.frame.height / 2 - window.frame.height / 2
                window.setFrameOrigin(NSPoint(x: centerX, y: centerY))
            }
            window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate()
        }
    }

    // MARK: - Menu

    @objc func toggleWindow() {
        guard let window = window else { return }
        if window.isVisible {
            window.orderOut(nil)
        } else {
            if let screen = NSScreen.main {
                // Origin (for both screen and window) is bottom left, growing upwards and to the right
                // Add half of the screen size - half of the window size to center
                let centerX = screen.frame.origin.x + screen.frame.width / 2 - window.frame.width / 2
                let centerY = screen.frame.origin.y + screen.frame.height / 2 - window.frame.height / 2
                window.setFrameOrigin(NSPoint(x: centerX, y: centerY))
            }
            window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate()
        }
    }

    @objc func showHistory() {}

    @objc func quit() {
        NSApplication.shared.terminate(nil)
    }
}
