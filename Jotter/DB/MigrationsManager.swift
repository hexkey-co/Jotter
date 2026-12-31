import Foundation
import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationsManager")

/// Manages database schema migrations with automatic backup and restore.
///
/// Before running pending migrations, the database is copied to a `.backup` file next to it.
/// If a migration fails, the copy is restored, so the database is either fully migrated or unchanged.
/// After a successful migration, the copy is removed.
enum MigrationsManager {

    /// All migrations, in the order they run. Never rename or reorder one that has shipped.
    private static var allMigrations: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("createEntryTable", migrate: MigrationV1_CreateEntryTable.migrate)
        migrator.registerMigration("createTagTables", migrate: MigrationV2_CreateTagTables.migrate)
        migrator.registerMigration("cleanupTagPunctuation", migrate: MigrationV3_CleanupTagPunctuation.migrate)
        migrator.registerMigration("normalizeUUIDsToText", migrate: MigrationV4_NormalizeUUIDsToText.migrate)
        migrator.registerMigration("fixMissingTagAssociations", migrate: MigrationV5_FixMissingTagAssociations.migrate)
        return migrator
    }

    /// Runs all pending migrations, restoring the database if one fails.
    ///
    /// - Parameters:
    ///   - dbQueue: The database queue to migrate
    ///   - migrator: The migrations to run. Tests pass their own to make one fail.
    /// - Throws: `AppError.saveFailed` if the backup or a migration fails
    static func migrate(_ dbQueue: DatabaseQueue, using migrator: DatabaseMigrator = allMigrations) throws {
        guard try !dbQueue.read(migrator.hasCompletedMigrations) else { return }

        // An in-memory database has nothing on disk to protect
        guard dbQueue.path != ":memory:" else {
            try migrator.migrate(dbQueue)
            return
        }

        let backupPath = dbQueue.path + ".backup"
        let backup: DatabaseQueue
        do {
            // SQLite's backup API copies a consistent snapshot, which copying the files does not guarantee
            backup = try DatabaseQueue(path: backupPath)
            try dbQueue.backup(to: backup)
        } catch {
            logger.error("Failed to create database backup: \(error.localizedDescription, privacy: .private)")
            throw AppError.saveFailed("Cannot create database backup before migration: \(error.localizedDescription)")
        }

        do {
            try migrator.migrate(dbQueue)
        } catch {
            logger.error("Database migration failed: \(error.localizedDescription, privacy: .private)")
            do {
                try backup.backup(to: dbQueue)
            } catch let restoreError {
                logger.fault("Failed to restore database backup: \(restoreError.localizedDescription, privacy: .private)")
                throw AppError.saveFailed("Migration failed AND backup restoration failed. Your data is in the backup file at: \(backupPath). Error: \(restoreError.localizedDescription)")
            }
            try? removeBackup(backup)
            throw AppError.saveFailed("Migration failed: \(error.localizedDescription). Database has been restored from backup.")
        }

        try? removeBackup(backup)
        logger.info("Database migrations completed successfully")
    }

    private static func removeBackup(_ backup: DatabaseQueue) throws {
        try backup.close()
        try FileManager.default.removeItem(atPath: backup.path)
    }
}
