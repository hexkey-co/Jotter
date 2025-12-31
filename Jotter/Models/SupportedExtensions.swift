//
//  SupportedExtensions.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import UniformTypeIdentifiers

enum SupportedExtensions: String {
    case json = "json"
    case txt = "txt"

    var dotted: String {
        switch self {
        case .json:
            return ".json"
        case .txt:
            return ".txt"
        }
    }

    var typeIdentifier: UTType {
        switch self {
        case .json: return UTType.json
        case .txt: return UTType.plainText
        }
    }

    func exportFilename() -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy_MM_dd"
        return "jotter_export_\(dateFormatter.string(from: .now))\(self.dotted)"
    }
}
