import Foundation
import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "DatabaseManager")

private let NOTES_DB_NAME: String = {
    #if DEBUG
    return "notes_debug.sqlite"
    #else
    return "notes.sqlite"
    #endif
}()

final class DatabaseManager {
    let dbQueue: DatabaseQueue

    init() throws {
        logger.info("Initializing DatabaseManager")

        let fileManager = FileManager.default
        let appSupportURL = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("Jotter")

        try fileManager.createDirectory(at: appSupportURL, withIntermediateDirectories: true)

        let dbURL = appSupportURL.appendingPathComponent(NOTES_DB_NAME)
        logger.info("Database location: \(dbURL.path, privacy: .public)")

        #if DEBUG
        if ProcessInfo.processInfo.environment["RESET_DEBUG_DB"] == "1" ||
           ProcessInfo.processInfo.environment["RESET_DEBUG_DB"]?.lowercased() == "true" {
            let dbPath = dbURL.path
            if fileManager.fileExists(atPath: dbPath) {
                logger.warning("[DEBUG MODE] Deleting database file at: \(dbPath, privacy: .private)")
                try? fileManager.removeItem(at: dbURL)
                try? fileManager.removeItem(atPath: dbPath + "-wal")
                try? fileManager.removeItem(atPath: dbPath + "-shm")
            }
        }
        #endif

        dbQueue = try DatabaseQueue(path: dbURL.path)
        logger.info("DatabaseManager initialization complete")
    }
}
