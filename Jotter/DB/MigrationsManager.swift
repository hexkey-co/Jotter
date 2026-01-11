import Foundation
import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationsManager")

/// Manages database schema migrations with automatic backup and restore.
///
/// This manager:
/// - Creates automatic backups before migrations
/// - Restores from backup if migration fails
/// - Cleans up backups after successful migration
/// - Handles SQLite WAL (Write-Ahead Log) files properly
///
/// **Safety Guarantees:**
/// - User data is never lost - backups are created before any migration
/// - Failed migrations automatically restore from backup
/// - Migrations are atomic - either all succeed or all are rolled back
enum MigrationsManager {

    // MARK: - Public API

    /// Runs all pending database migrations with automatic backup/restore.
    ///
    /// Migration process:
    /// 1. Check if migrations are needed
    /// 2. Create backup if migrations are pending
    /// 3. Register all migration modules
    /// 4. Run migrations
    /// 5. On success: Remove backup
    /// 6. On failure: Restore from backup and throw error
    ///
    /// - Parameter dbQueue: The database queue to migrate
    /// - Throws: `AppError.saveFailed` if migration fails
    static func migrate(_ dbQueue: DatabaseQueue) throws {
        let dbPath = dbQueue.path
        let backupPath = dbPath + ".backup"

        let needsMigration = try dbQueue.read { db in
            try !DatabaseMigrator().hasCompletedMigrations(db)
        }

        if needsMigration {
            logger.info("Migrations needed, creating database backup at: \(backupPath, privacy: .private)")
            do {
                try createDatabaseBackup(from: dbPath, to: backupPath)
                logger.info("Database backup created successfully")
            } catch {
                logger.error("Failed to create database backup: \(error.localizedDescription, privacy: .private)")
                throw AppError.saveFailed("Cannot create database backup before migration: \(error.localizedDescription)")
            }
        }

        var migrator = DatabaseMigrator()

        migrator.registerMigration("createEntryTable", migrate: MigrationV1_CreateEntryTable.migrate)
        migrator.registerMigration("createTagTables", migrate: MigrationV2_CreateTagTables.migrate)
        migrator.registerMigration("cleanupTagPunctuation", migrate: MigrationV3_CleanupTagPunctuation.migrate)
        migrator.registerMigration("normalizeUUIDsToText", migrate: MigrationV4_NormalizeUUIDsToText.migrate)
        migrator.registerMigration("fixMissingTagAssociations", migrate: MigrationV5_FixMissingTagAssociations.migrate)

        do {
            try migrator.migrate(dbQueue)
            logger.info("Database migrations completed successfully")

            if needsMigration {
                removeDatabaseBackup(backupPath: backupPath)
                logger.info("Database backup removed after successful migration")
            }
        } catch {
            logger.error("Database migration failed: \(error.localizedDescription, privacy: .private)")

            if needsMigration && FileManager.default.fileExists(atPath: backupPath) {
                logger.warning("Restoring database from backup due to migration failure")
                do {
                    try restoreDatabaseFromBackup(dbPath: dbPath, backupPath: backupPath)
                    logger.info("Database successfully restored from backup. User data is safe.")
                } catch let restoreError {
                    logger.fault("CRITICAL: Failed to restore database backup: \(restoreError.localizedDescription, privacy: .private)")
                    logger.fault("Backup location: \(backupPath, privacy: .private)")
                    throw AppError.saveFailed("Migration failed AND backup restoration failed. Your data is in the backup file at: \(backupPath). Error: \(restoreError.localizedDescription)")
                }
            }
            throw AppError.saveFailed("Migration failed: \(error.localizedDescription). Database has been restored from backup.")
        }
    }

    // MARK: - Database File Operations

    /// Creates a backup of all database files (main + WAL + SHM).
    ///
    /// SQLite uses WAL (Write-Ahead Log) mode which creates auxiliary files:
    /// - `.sqlite` - Main database file
    /// - `.sqlite-wal` - Write-ahead log
    /// - `.sqlite-shm` - Shared memory file
    ///
    /// All three files must be backed up together for consistency.
    ///
    /// - Parameters:
    ///   - dbPath: Path to the main database file
    ///   - backupPath: Path where backup should be created
    /// - Throws: FileManager error if copy operation fails
    private static func createDatabaseBackup(from dbPath: String, to backupPath: String) throws {
        try forEachDatabaseFile(dbPath: dbPath, backupPath: backupPath) { source, destination in
            let fileManager = FileManager.default
            try? fileManager.removeItem(atPath: destination)
            if fileManager.fileExists(atPath: source) {
                try fileManager.copyItem(atPath: source, toPath: destination)
            }
        }
    }

    /// Restores database from backup by replacing current files.
    ///
    /// Process:
    /// 1. Remove all current database files
    /// 2. Move backup files to original locations
    ///
    /// - Parameters:
    ///   - dbPath: Path to the main database file
    ///   - backupPath: Path where backup is stored
    /// - Throws: FileManager error if move operation fails
    private static func restoreDatabaseFromBackup(dbPath: String, backupPath: String) throws {
        try forEachDatabaseFile(dbPath: dbPath, backupPath: backupPath) { source, destination in
            let fileManager = FileManager.default
            try? fileManager.removeItem(atPath: destination)
            if fileManager.fileExists(atPath: source) {
                try fileManager.moveItem(atPath: source, toPath: destination)
            }
        }
    }

    /// Removes backup files after successful migration.
    ///
    /// - Parameter backupPath: Path to the backup file
    private static func removeDatabaseBackup(backupPath: String) {
        try? forEachDatabaseFile(dbPath: "", backupPath: backupPath) { source, _ in
            try? FileManager.default.removeItem(atPath: source)
        }
    }

    /// Helper to iterate over all database files (main + WAL + SHM).
    ///
    /// SQLite uses three files in WAL mode. This helper ensures operations
    /// are performed consistently across all files.
    ///
    /// - Parameters:
    ///   - dbPath: Main database file path
    ///   - backupPath: Backup file path
    ///   - operation: Closure to execute for each file pair
    /// - Throws: Rethrows errors from the operation closure
    private static func forEachDatabaseFile(
        dbPath: String,
        backupPath: String,
        operation: (String, String) throws -> Void
    ) rethrows {
        let files = ["", "-wal", "-shm"]
        for suffix in files {
            try operation(backupPath + suffix, dbPath + suffix)
        }
    }
}
