//
//  CustomIntervalWindow.swift
//  Jotter
//
//  Created by José Duarte on 30/12/2025.
//

import AppKit
import Foundation
import SwiftUI

class CustomIntervalWindow: NSWindow {
    private var onCloseCallback: (() -> Void)?

    init(appState: AppState, format: SupportedExtensions, onExport: @escaping (Date, Date) -> Void, onClose: @escaping () -> Void) {
        self.onCloseCallback = onClose

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 350, height: 150),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )

        self.title = "Export - Custom Interval"
        self.isOpaque = false
        self.backgroundColor = NSColor.windowBackgroundColor
        self.level = .floating
        self.collectionBehavior = .moveToActiveSpace
        self.isReleasedWhenClosed = false

        let contentView = CustomIntervalView(
            appState: appState,
            format: format,
            onExport: { from, to in
                onExport(from, to)
            },
            onCancel: { [weak self] in
                self?.close()
            }
        )

        self.contentView = NSHostingView(rootView: contentView)
        self.center()
    }

    override func close() {
        super.close()
        onCloseCallback?()
        onCloseCallback = nil
    }
}
