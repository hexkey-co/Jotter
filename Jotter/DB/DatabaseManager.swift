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

/// Manages the database queue lifecycle and initialization.
///
/// This class:
/// - Creates the application support directory structure
/// - Initializes the GRDB database queue
/// - Handles debug-only database reset via environment variable
///
/// **Database Location:**
/// - Debug: `~/Library/Application Support/Jotter/notes_debug.sqlite`
/// - Release: `~/Library/Application Support/Jotter/notes.sqlite`
///
/// **Debug Reset:**
/// Set environment variable `RESET_DEBUG_DB=1` or `RESET_DEBUG_DB=true` to delete
/// the database on launch (debug builds only). Configure in Xcode scheme:
/// Edit Scheme → Run → Arguments → Environment Variables
final class DatabaseManager {
    /// The GRDB database queue for executing queries.
    let dbQueue: DatabaseQueue

    /// The URL of the database file
    let databaseURL: URL

    /// Initializes the database manager and creates the database queue.
    ///
    /// This initializer:
    /// 1. Creates the application support directory if needed
    /// 2. Determines database file path (debug vs release)
    /// 3. Checks for debug reset flag and deletes database if set
    /// 4. Creates GRDB DatabaseQueue
    ///
    /// - Throws: FileManager error if directory creation fails, or GRDB error if database initialization fails
    init() throws {
        logger.info("Initializing DatabaseManager")

        let fileManager = FileManager.default
        let appSupportURL = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("Jotter")

        try fileManager.createDirectory(at: appSupportURL, withIntermediateDirectories: true)

        let dbURL = appSupportURL.appendingPathComponent(NOTES_DB_NAME)
        logger.info("Database location: \(dbURL.path, privacy: .public)")

        #if DEBUG
        // Debug-only feature: Delete database on launch if RESET_DEBUG_DB environment variable is set
        // This is useful for testing migrations and starting with a clean slate during development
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

        self.databaseURL = dbURL
        dbQueue = try DatabaseQueue(path: dbURL.path)
        logger.info("DatabaseManager initialization complete")
    }
}
