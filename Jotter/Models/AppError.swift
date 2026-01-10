//
//  AppError.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation

enum AppError: LocalizedError {
    case saveFailed(String)
    case exportFailed(String)
    case deleteFailed(String)

    var errorDescription: String? {
        switch self {
        case .saveFailed(let message):
            return "Failed to save note: \(message)"
        case .exportFailed(let message):
            return "Failed to export data: \(message)"
        case .deleteFailed(let message):
            return "Failed to delete note: \(message)"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .saveFailed:
            return "Please try again. If the problem persists, check disk space and permissions."
        case .exportFailed:
            return "Please ensure you have write permissions for the selected location and try again."
        case .deleteFailed:
            return "Please try again. If the problem persists, restart the application."
        }
    }
}
