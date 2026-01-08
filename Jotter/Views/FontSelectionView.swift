//
//  FontSelectionView.swift
//  Jotter
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI

let DEFAULT_FONT_SIZE: Double = 16.0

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
                if !NSFontPanel.shared.isVisible {
                    NSFontPanel.shared.orderOut(nil)
                }
                
                if self.fontPickerDelegate == nil {
                    self.fontPickerDelegate = FontPickerDelegate(parent: self)
                }
                NSFontManager.shared.target = self.fontPickerDelegate as AnyObject
                NSFontPanel.shared.setPanelFont(selectedFont, isMultiple: false)
                NSFontPanel.shared.orderBack(nil)
            }
        }
        // Ensures the Spacer works when FontSelectionView
        // is embedded in other views
        .frame(maxWidth: .infinity)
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

