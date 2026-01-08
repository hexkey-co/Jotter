//
//  FontSelectionView.swift
//  Jotter
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI

struct FontSelectionView: View {
    @Binding var selectedFont: NSFont

    @State private var fontPickerDelegate: FontPickerDelegate?
    
    var prefixText = "Font —"
    var buttonText = "Choose..."
    
    var body: some View {
        HStack {
            Text("\(prefixText) \(selectedFont.displayName ?? selectedFont.fontName) \(String(format:"%.1f", selectedFont.pointSize))"
            )
            // Ensure the text hugs the left
            .frame(alignment: .leading)
            // Push the button to the right
            Spacer()
            
            Button(buttonText) {
                // Create delegate if needed
                if self.fontPickerDelegate == nil {
                    self.fontPickerDelegate = FontPickerDelegate(parent: self)
                }

                // Configure font panel
                NSFontManager.shared.target = self.fontPickerDelegate as AnyObject
                NSFontPanel.shared.setPanelFont(selectedFont, isMultiple: false)

                // Show font panel
                NSFontPanel.shared.orderBack(nil)
            }
        }
        // Ensures the Spacer works when FontSelectionView
        // is embedded in other views
        .frame(maxWidth: .infinity)
        .onDisappear {
            // Clean up font panel state when view disappears
            if NSFontManager.shared.target === fontPickerDelegate as AnyObject {
                NSFontManager.shared.target = nil
            }
        }
    }
}

class FontPickerDelegate {
    var parent: FontSelectionView
    
    init(parent: FontSelectionView) {
        self.parent = parent
    }
    
    @objc func changeFont(_ sender: NSFontManager) {
        self.parent.selectedFont = NSFontManager.shared.convert(self.parent.selectedFont)
    }
}

#Preview {
    FontSelectionView(selectedFont: .constant(.systemFont(ofSize: 16)))
}

