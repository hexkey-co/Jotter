import Foundation
import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationsManager")

enum MigrationsManager {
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

    private static func createDatabaseBackup(from dbPath: String, to backupPath: String) throws {
        let fileManager = FileManager.default
        try? fileManager.removeItem(atPath: backupPath)
        try? fileManager.removeItem(atPath: backupPath + "-wal")
        try? fileManager.removeItem(atPath: backupPath + "-shm")
        try fileManager.copyItem(atPath: dbPath, toPath: backupPath)
        if fileManager.fileExists(atPath: dbPath + "-wal") {
            try fileManager.copyItem(atPath: dbPath + "-wal", toPath: backupPath + "-wal")
        }
        if fileManager.fileExists(atPath: dbPath + "-shm") {
            try fileManager.copyItem(atPath: dbPath + "-shm", toPath: backupPath + "-shm")
        }
    }

    private static func restoreDatabaseFromBackup(dbPath: String, backupPath: String) throws {
        let fileManager = FileManager.default
        try? fileManager.removeItem(atPath: dbPath)
        try? fileManager.removeItem(atPath: dbPath + "-wal")
        try? fileManager.removeItem(atPath: dbPath + "-shm")
        try fileManager.moveItem(atPath: backupPath, toPath: dbPath)
        if fileManager.fileExists(atPath: backupPath + "-wal") {
            try fileManager.moveItem(atPath: backupPath + "-wal", toPath: dbPath + "-wal")
        }
        if fileManager.fileExists(atPath: backupPath + "-shm") {
            try fileManager.moveItem(atPath: backupPath + "-shm", toPath: dbPath + "-shm")
        }
    }

    private static func removeDatabaseBackup(backupPath: String) {
        let fileManager = FileManager.default
        try? fileManager.removeItem(atPath: backupPath)
        try? fileManager.removeItem(atPath: backupPath + "-wal")
        try? fileManager.removeItem(atPath: backupPath + "-shm")
    }
}
