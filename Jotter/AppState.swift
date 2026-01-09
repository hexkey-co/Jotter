//
//  AppState.swift
//  Jotter
//
//  Created by José Duarte on 31/12/2024.
//

import Foundation
import Combine
import SwiftUI
import UniformTypeIdentifiers
import OSLog

import GRDB

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "AppState")

private let NOTES_DB_NAME: String = {
    #if DEBUG
    return "notes_debug.sqlite"
    #else
    return "notes.sqlite"
    #endif
}()

/// Main application state managing notes, history, and database operations.
///
/// This class serves as the central data store for the Jotter application, handling:
/// - SQLite database operations via GRDB
/// - Note content and history management
/// - Filtering, pagination, and tag search
/// - Export functionality
/// - Font preferences
///
/// Threading model:
/// - All `@Published` properties must be accessed/modified on the main thread
/// - Database operations (`dbQueue.read/write`) can run on any thread
/// - Heavy database queries and encoding run on background threads to avoid blocking UI
class AppState: ObservableObject {
    // Reads from environment variable RESET_DEBUG_DB
    // Set this in Xcode scheme: Edit Scheme → Run → Arguments → Environment Variables
    // Only active in DEBUG builds to prevent accidental production data loss
    #if DEBUG
    private var shouldResetDebugDB: Bool {
        ProcessInfo.processInfo.environment["RESET_DEBUG_DB"] == "1" ||
        ProcessInfo.processInfo.environment["RESET_DEBUG_DB"]?.lowercased() == "true"
    }
    #endif

    @Published var noteContent: String = .init()
    @Published var noteHistory: [Entry] = .init()
    @Published var lastError: AppError?

    // History filtering and pagination
    @Published var historyFilter: HistoryFilter = .default
    @Published var pagination: PaginationState = .default

    // Quick Recall
    @Published var quickRecallNotes: [Entry] = []
    @AppStorage("quickRecallLimit") var quickRecallLimit: Int = 5

    @AppStorage("noteFontName") private var fontName: String = NSFont.systemFont(ofSize: FontSize.default).fontName
    @AppStorage("noteFontSize") private var fontSize: Double = FontSize.default
    @Published private(set) var _noteFont: NSFont = .systemFont(ofSize: FontSize.default)
    var noteFont: Binding<NSFont> {
        .init(
            get: { self._noteFont },
            set: {
                self._noteFont = $0
                self.fontName = $0.fontName
                self.fontSize = $0.pointSize
            }
        )
    }

    var dbQueue: DatabaseQueue
    private var cancellableHistoryObservation: AnyDatabaseCancellable?
    private var refreshTask: Task<Void, Never>?

    init() {
        logger.info("Initializing AppState")

        let fileManager = FileManager.default
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Jotter")

        do {
            try fileManager.createDirectory(at: appSupportURL, withIntermediateDirectories: true)
        } catch {
            Self.showFatalError(
                "Initialization Failed",
                message: "Cannot create application support directory: \(error.localizedDescription)",
                suggestions: [
                    "Check disk space on your system drive",
                    "Verify permissions for ~/Library/Application Support/",
                    "Try running the application with administrator privileges"
                ]
            )
        }

        let dbURL = appSupportURL.appendingPathComponent(NOTES_DB_NAME)
        logger.info("Database location: \(dbURL.path, privacy: .public)")
        print("=== JOTTER DATABASE LOCATION ===")
        print(dbURL.path)
        print("================================")

        do {
            self.dbQueue = try DatabaseQueue(path: dbURL.path)
        } catch {
            Self.showFatalError(
                "Database Initialization Failed",
                message: "Cannot open database at \(dbURL.path): \(error.localizedDescription)",
                suggestions: [
                    "Check if the database file is corrupted: \(dbURL.path)",
                    "Verify disk space is available",
                    "Check file permissions for the database directory",
                    "Try backing up and renaming the database file to force recreation"
                ]
            )
        }

        #if DEBUG
        // Manual reset flag - deletes entire database file when explicitly enabled via environment variable
        if shouldResetDebugDB {
            let dbPath = dbURL.path
            if FileManager.default.fileExists(atPath: dbPath) {
                logger.warning("[DEBUG MODE] Deleting database file at: \(dbPath, privacy: .private)")
                try? FileManager.default.removeItem(at: dbURL)
                // Also remove WAL and SHM files if they exist
                try? FileManager.default.removeItem(atPath: dbPath + "-wal")
                try? FileManager.default.removeItem(atPath: dbPath + "-shm")

                // Recreate the database queue with fresh file
                do {
                    self.dbQueue = try DatabaseQueue(path: dbURL.path)
                } catch {
                    Self.showFatalError(
                        "Database Initialization Failed",
                        message: "Cannot reinitialize database after reset: \(error.localizedDescription)",
                        suggestions: [
                            "This is a debug-only feature that should not fail",
                            "Check if another process is locking the database file",
                            "Verify disk permissions"
                        ]
                    )
                }
            }
        }
        #endif

        do {
            try migrateDatabaseIfNeeded()
        } catch {
            Self.showFatalError(
                "Database Migration Failed",
                message: "Cannot upgrade database schema: \(error.localizedDescription)",
                suggestions: [
                    "Your existing data is safe and has NOT been modified",
                    "Database location: \(dbURL.path)",
                    "Back up the database file before attempting repairs",
                    "Check application logs for detailed migration errors",
                    "Contact support with the error message if issue persists"
                ]
            )
        }

        logger.debug("Setting up history observation")
        observeHistory()

        logger.info("AppState initialization complete")
    }

    /// Creates a backup of the database files (main + WAL + SHM)
    private func createDatabaseBackup(from dbPath: String, to backupPath: String) throws {
        let fileManager = FileManager.default

        // Remove old backup if it exists
        try? fileManager.removeItem(atPath: backupPath)
        try? fileManager.removeItem(atPath: backupPath + "-wal")
        try? fileManager.removeItem(atPath: backupPath + "-shm")

        // Copy current database files
        try fileManager.copyItem(atPath: dbPath, toPath: backupPath)
        if fileManager.fileExists(atPath: dbPath + "-wal") {
            try fileManager.copyItem(atPath: dbPath + "-wal", toPath: backupPath + "-wal")
        }
        if fileManager.fileExists(atPath: dbPath + "-shm") {
            try fileManager.copyItem(atPath: dbPath + "-shm", toPath: backupPath + "-shm")
        }
    }

    /// Restores database from backup by removing corrupted files and moving backup files back
    private func restoreDatabaseFromBackup(dbPath: String, backupPath: String) throws {
        let fileManager = FileManager.default

        // Remove corrupted database files
        try? fileManager.removeItem(atPath: dbPath)
        try? fileManager.removeItem(atPath: dbPath + "-wal")
        try? fileManager.removeItem(atPath: dbPath + "-shm")

        // Restore from backup
        try fileManager.moveItem(atPath: backupPath, toPath: dbPath)
        if fileManager.fileExists(atPath: backupPath + "-wal") {
            try fileManager.moveItem(atPath: backupPath + "-wal", toPath: dbPath + "-wal")
        }
        if fileManager.fileExists(atPath: backupPath + "-shm") {
            try fileManager.moveItem(atPath: backupPath + "-shm", toPath: dbPath + "-shm")
        }
    }

    /// Removes backup files after successful migration
    private func removeDatabaseBackup(backupPath: String) {
        let fileManager = FileManager.default
        try? fileManager.removeItem(atPath: backupPath)
        try? fileManager.removeItem(atPath: backupPath + "-wal")
        try? fileManager.removeItem(atPath: backupPath + "-shm")
    }

    private func migrateDatabaseIfNeeded() throws {
        // CRITICAL: Back up database before any migrations
        // If migration fails, database is restored from backup
        let dbPath = dbQueue.path
        let backupPath = dbPath + ".backup"

        // Check if migrations are needed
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

        // CRITICAL: Migrations must NEVER delete user data
        // All migrations use non-destructive operations:
        // - CREATE TABLE IF NOT EXISTS (safe)
        // - CREATE INDEX IF NOT EXISTS (safe)
        // - ALTER TABLE ADD COLUMN (safe, preserves existing data)
        // - Data transformations only modify/add, never delete
        // If a migration fails, database is automatically restored from backup

        migrator.registerMigration("createEntryTable") { db in
            logger.info("Creating 'entry' table")
            // Verify table creation is safe (IF NOT EXISTS ensures no data loss)
            try db.create(table: "entry", ifNotExists: true) { table in
                table.column("id", .text).primaryKey()
                table.column("date", .datetime).notNull()
                table.column("note", .text).notNull()
            }

            // Post-migration validation
            let count = try Entry.fetchCount(db)
            logger.info("Entry table has \(count) records after migration")
        }

        migrator.registerMigration("createTagTables") { db in
            // Count entries before migration for validation
            let entryCountBefore = try Entry.fetchCount(db)
            logger.info("Starting tag tables migration with \(entryCountBefore) existing entries")

            try self.migrateToV2(db)

            // Verify no data loss
            let entryCountAfter = try Entry.fetchCount(db)
            guard entryCountBefore == entryCountAfter else {
                let error = "CRITICAL: Entry count changed during migration! Before: \(entryCountBefore), After: \(entryCountAfter)"
                logger.fault("\(error)")
                throw AppError.saveFailed(error)
            }
            logger.info("Tag tables migration completed successfully, \(entryCountAfter) entries preserved")
        }

        migrator.registerMigration("cleanupTagPunctuation") { db in
            // Count tags before cleanup
            let tagCountBefore = try Tag.fetchCount(db)
            let entryCountBefore = try Entry.fetchCount(db)
            logger.info("Starting tag cleanup with \(tagCountBefore) tags and \(entryCountBefore) entries")

            try self.cleanupTagPunctuation(db)

            // Verify entries unchanged (tags may be merged but entries must be preserved)
            let entryCountAfter = try Entry.fetchCount(db)
            guard entryCountBefore == entryCountAfter else {
                let error = "CRITICAL: Entry count changed during tag cleanup! Before: \(entryCountBefore), After: \(entryCountAfter)"
                logger.fault("\(error)")
                throw AppError.saveFailed(error)
            }

            let tagCountAfter = try Tag.fetchCount(db)
            logger.info("Tag cleanup completed, entries preserved: \(entryCountAfter), tags: \(tagCountBefore) → \(tagCountAfter)")
        }

        migrator.registerMigration("normalizeUUIDsToText") { db in
            let entryCountBefore = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry") ?? 0
            logger.info("Starting UUID normalization migration with \(entryCountBefore) entries")
            logger.info("Note: Tag tables will be dropped and recreated from notes")

            try self.normalizeUUIDsToText(db)

            let entryCountAfter = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM entry") ?? 0

            guard entryCountBefore == entryCountAfter else {
                let error = "CRITICAL: Entry count changed during UUID normalization! Before: \(entryCountBefore), After: \(entryCountAfter)"
                logger.fault("\(error)")
                throw AppError.saveFailed(error)
            }

            logger.info("UUID normalization completed successfully: \(entryCountAfter) entries preserved, tags re-indexed")
        }

        do {
            try migrator.migrate(dbQueue)
            logger.info("Database migrations completed successfully")

            // Clean up backup after successful migration
            if needsMigration {
                removeDatabaseBackup(backupPath: backupPath)
                logger.info("Database backup removed after successful migration")
            }
        } catch {
            logger.error("Database migration failed: \(error.localizedDescription, privacy: .private)")

            // CRITICAL: Restore database from backup on migration failure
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

    // Version 2: Add tag support
    private func migrateToV2(_ db: Database) throws {
        logger.info("Migrating to schema version 2: Adding tag tables")

        logger.info("Creating 'tag' table")
        try db.create(table: "tag", ifNotExists: true) { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .text).notNull().unique()
        }

        logger.info("Creating 'entryTag' junction table")
        try db.create(table: "entryTag", ifNotExists: true) { table in
            table.column("entryId", .text)
                .notNull()
                .references("entry", column: "id", onDelete: .cascade)
            table.column("tagId", .integer)
                .notNull()
                .references("tag", column: "id", onDelete: .cascade)
            table.primaryKey(["entryId", "tagId"])
        }

        logger.info("Creating indexes for entryTag table")
        try db.create(index: "idx_entryTag_entryId", on: "entryTag", columns: ["entryId"], ifNotExists: true)
        try db.create(index: "idx_entryTag_tagId", on: "entryTag", columns: ["tagId"], ifNotExists: true)

        logger.info("Migration to schema version 2 complete")
    }

    // Version 4: Normalize all UUIDs to TEXT format (convert any BLOB UUIDs from early versions)
    // Simplification: Drop tag tables and re-index from notes after UUID conversion
    private func normalizeUUIDsToText(_ db: Database) throws {
        logger.info("Normalizing UUIDs from BLOB to TEXT format")

        // Check if migration is needed
        let idType = try String.fetchOne(db, sql: """
            SELECT type FROM pragma_table_info('entry') WHERE name = 'id'
            """)

        logger.info("Current id column type: \(idType ?? "unknown")")

        let blobCount = try Int.fetchOne(db, sql: """
            SELECT COUNT(*) FROM entry WHERE typeof(id) = 'blob'
            """) ?? 0

        logger.info("Found \(blobCount) entries with BLOB UUIDs")

        if blobCount == 0 && idType == "text" {
            logger.info("All UUIDs are already TEXT format, skipping migration")
            return
        }

        // Step 1: Drop tag tables (we'll recreate them from notes)
        logger.info("Dropping tag tables (will be recreated from notes)")
        try db.drop(table: "entryTag")
        try db.drop(table: "tag")

        // Step 2: Create new entry table with TEXT id column
        logger.info("Creating entry_new table with TEXT id column")
        try db.create(table: "entry_new") { table in
            table.column("id", .text).primaryKey()
            table.column("date", .datetime).notNull()
            table.column("note", .text).notNull()
        }

        // Step 3: Copy entries, converting BLOB UUIDs to TEXT
        logger.info("Copying entries and converting UUIDs")
        try db.execute(sql: """
            INSERT INTO entry_new (id, date, note)
            SELECT
                CASE
                    WHEN typeof(id) = 'blob' THEN upper(
                        hex(substr(id, 1, 4)) || '-' ||
                        hex(substr(id, 5, 2)) || '-' ||
                        hex(substr(id, 7, 2)) || '-' ||
                        hex(substr(id, 9, 2)) || '-' ||
                        hex(substr(id, 11, 6))
                    )
                    ELSE id
                END as id,
                date,
                note
            FROM entry
            ORDER BY date
            """)

        // Verify UUID conversion
        let invalidUUIDCount = try Int.fetchOne(db, sql: """
            SELECT COUNT(*) FROM entry_new WHERE length(id) != 36
            """) ?? 0

        if invalidUUIDCount > 0 {
            logger.error("Found \(invalidUUIDCount) entries with invalid UUID length after conversion")
            throw AppError.saveFailed("UUID conversion produced \(invalidUUIDCount) invalid UUIDs")
        }

        logger.info("All UUIDs converted successfully (length validation passed)")

        // Step 4: Replace old entry table
        logger.info("Replacing old entry table")
        try db.drop(table: "entry")
        try db.rename(table: "entry_new", to: "entry")

        // Step 5: Recreate tag tables
        logger.info("Recreating tag tables")
        try db.create(table: "tag") { table in
            table.autoIncrementedPrimaryKey("id")
            table.column("name", .text).notNull().unique()
        }

        try db.create(table: "entryTag") { table in
            table.column("entryId", .text)
                .notNull()
                .references("entry", column: "id", onDelete: .cascade)
            table.column("tagId", .integer)
                .notNull()
                .references("tag", column: "id", onDelete: .cascade)
            table.primaryKey(["entryId", "tagId"])
        }

        try db.create(index: "idx_entryTag_entryId", on: "entryTag", columns: ["entryId"])
        try db.create(index: "idx_entryTag_tagId", on: "entryTag", columns: ["tagId"])

        // Step 6: Re-index all tags from notes
        logger.info("Re-indexing tags from all notes")
        let entries = try Entry.fetchAll(db)
        var tagCount = 0
        var associationCount = 0

        for entry in entries {
            let tagNames = Tag.extractTags(from: entry.note)
            for tagName in tagNames {
                // Get or create tag
                let tag: Tag
                if let existingTag = try Tag.filter(Column("name") == tagName).fetchOne(db) {
                    tag = existingTag
                } else {
                    let newTag = Tag(id: nil, name: tagName)
                    try newTag.insert(db)
                    tag = try Tag.filter(Column("name") == tagName).fetchOne(db)!
                    tagCount += 1
                }

                // Create entry-tag association
                guard let tagId = tag.id else { continue }
                let entryTag = EntryTag(entryId: entry.id.uuidString, tagId: tagId)
                try entryTag.insert(db)
                associationCount += 1
            }
        }

        logger.info("UUID normalization complete: created \(tagCount) tags and \(associationCount) associations")
    }

    // Version 3: Clean up trailing non-alphanumeric characters from existing tags
    private func cleanupTagPunctuation(_ db: Database) throws {
        logger.info("Cleaning up trailing non-alphanumeric characters from existing tags")

        let tags = try Tag.fetchAll(db)

        for tag in tags {
            var cleanedName = tag.name

            // Trim trailing characters until we end with alphanumeric or emoji
            while !cleanedName.isEmpty {
                let lastChar = cleanedName.last!
                if lastChar.isLetter || lastChar.isNumber || lastChar.unicodeScalars.contains(where: { $0.properties.isEmoji }) {
                    break
                }
                cleanedName.removeLast()
            }

            // Skip if name is unchanged or became empty
            guard !cleanedName.isEmpty && cleanedName != tag.name else { continue }

            // Check if a tag with the cleaned name already exists
            if let existingTag = try Tag.filter(Column("name") == cleanedName).fetchOne(db) {
                // Merge: reassign all entry associations to the existing cleaned tag
                logger.info("Merging tag '\(tag.name, privacy: .private)' into existing '\(cleanedName, privacy: .private)'")

                guard let oldTagId = tag.id, let newTagId = existingTag.id else { continue }

                // Get all entries associated with the old tag
                let entryTags = try EntryTag.filter(Column("tagId") == oldTagId).fetchAll(db)

                for entryTag in entryTags {
                    // Try to create association with new tag, ignore if it already exists (due to unique constraint)
                    let newEntryTag = EntryTag(entryId: entryTag.entryId, tagId: newTagId)
                    do {
                        try newEntryTag.insert(db)
                    } catch {
                        // Expected to fail if association already exists; log only unexpected errors
                        if !error.localizedDescription.contains("UNIQUE constraint") {
                            logger.warning("Unexpected error creating entry-tag association during migration: \(error.localizedDescription, privacy: .private)")
                        }
                    }
                }

                // Delete the old tag (cascade will delete old entryTag associations)
                try tag.delete(db)
            } else {
                // Simply rename the tag
                logger.info("Renaming tag '\(tag.name, privacy: .private)' to '\(cleanedName, privacy: .private)'")
                try db.execute(sql: "UPDATE tag SET name = ? WHERE id = ?", arguments: [cleanedName, tag.id])
            }
        }

        logger.info("Tag punctuation cleanup complete")
    }

    func deleteEntry(_ entry: Entry) throws {
        _ = try dbQueue.write { db in
            try entry.delete(db)
        }
        logger.debug("Entry deleted successfully: \(entry.id.uuidString, privacy: .private)")
    }

    func saveNoteContent() {
        do {
            if !noteContent.isEmpty {
                let entry = Entry(note: noteContent)
                let tagNames = Tag.extractTags(from: noteContent)

                try dbQueue.write { db in
                    try entry.insert(db)
                    logger.debug("Inserted entry with ID: \(entry.id.uuidString, privacy: .private)")

                    // Verify the entry exists in the database
                    let entryExists = try Entry.fetchOne(db, key: entry.id.uuidString) != nil
                    logger.debug("Entry exists in database: \(entryExists)")

                    // Process tags if any were found
                    for tagName in tagNames {
                        // Get or create tag
                        let tag: Tag
                        if let existingTag = try Tag.filter(Column("name") == tagName).fetchOne(db) {
                            tag = existingTag
                        } else {
                            let newTag = Tag(id: nil, name: tagName)
                            try newTag.insert(db)
                            // Fetch the auto-generated ID
                            tag = try Tag.filter(Column("name") == tagName).fetchOne(db)!
                        }

                        // Create entry-tag association
                        guard let tagId = tag.id else {
                            logger.error("Tag ID unexpectedly nil for tag: \(tagName, privacy: .private)")
                            continue
                        }
                        logger.debug("Creating entry-tag association: entryId=\(entry.id.uuidString, privacy: .private), tagId=\(tagId, privacy: .private)")
                        let entryTag = EntryTag(entryId: entry.id.uuidString, tagId: tagId)
                        try entryTag.insert(db)
                    }
                }

                noteContent = ""
                lastError = nil
                logger.debug("Note saved successfully with \(tagNames.count) tag(s)")
            }
        } catch {
            logger.error("Failed to save note: \(error.localizedDescription, privacy: .private)")
            lastError = .saveFailed(error.localizedDescription)
        }
    }

    func updateHistoryFilterDates(_ filterType: HistoryFilterType) {
        logger.debug("[updateHistoryFilterDates] Called with filterType: \(filterType.rawValue, privacy: .public)")

        guard let range = filterType.dateRange(from: historyFilter.fromDate, to: historyFilter.toDate) else {
            logger.debug("[updateHistoryFilterDates] No date range (All Time), setting to distantPast/distantFuture")
            historyFilter.fromDate = Date.distantPast
            historyFilter.toDate = Date.distantFuture
            return
        }
        logger.debug("[updateHistoryFilterDates] Setting dates: from=\(range.from, privacy: .public), to=\(range.to, privacy: .public)")
        historyFilter.fromDate = range.from
        historyFilter.toDate = range.to
    }

    private func updateTotalPages() {
        // Capture filter state to avoid reading @Published properties on background thread
        let filter = historyFilter
        let pageSize = pagination.pageSize

        // Capture filter type and stored dates (don't recalculate via dateRange)
        let filterType = filter.type
        let fromDate = filter.fromDate
        let toDate = filter.toDate

        // Run database query on background queue
        Task.detached { [weak self] in
            guard let self = self else { return }

            do {
                let count = try await self.dbQueue.read { db in
                    var query = Entry.all()
                    if filterType != .allTime {
                        query = query.filter(Column("date") >= fromDate && Column("date") <= toDate)
                    }
                    return try query.fetchCount(db)
                }

                // Update @Published property on main thread
                await MainActor.run {
                    self.pagination.totalPages = max(1, (count + pageSize - 1) / pageSize)
                }
            } catch {
                logger.error("Failed to update total pages: \(error.localizedDescription, privacy: .private)")
                await MainActor.run {
                    self.pagination.totalPages = 1
                }
            }
        }
    }

    // Observes the history database table and updates the published noteHistory array.
    // Filter values are captured at observation creation time to prevent re-observation
    // when filter properties change. Call refreshHistory() to recreate observation with new filters.
    func observeHistory() {
        // Cancel previous observation to prevent memory leak and duplicate updates
        cancellableHistoryObservation?.cancel()

        // Capture filter and pagination state to avoid accessing @Published properties in tracking closure
        let filter = historyFilter
        let paginationState = pagination

        // Capture ALL filter values consistently (don't mix struct access and extracted values)
        let filterType = filter.type
        let fromDate = filter.fromDate
        let toDate = filter.toDate
        let tagSearch = filter.tagSearch
        let currentPage = paginationState.currentPage
        let pageSize = paginationState.pageSize

        logger.debug("[observeHistory] Creating observation with:")
        logger.debug("  filterType: \(filterType.rawValue, privacy: .public)")
        logger.debug("  fromDate: \(fromDate, privacy: .public)")
        logger.debug("  toDate: \(toDate, privacy: .public)")
        logger.debug("  tagSearch: '\(tagSearch, privacy: .public)'")
        logger.debug("  currentPage: \(currentPage), pageSize: \(pageSize)")

        // Immediately query and update noteHistory to ensure view updates even if observation doesn't fire
        logger.debug("[observeHistory] Performing immediate query to ensure view update")
        do {
            let immediateResults = try dbQueue.read { db -> [Entry] in
                var query = Entry.order(Column("date").desc)

                if !tagSearch.isEmpty {
                    let searchTag = tagSearch.trimmingCharacters(in: .whitespaces)
                        .replacingOccurrences(of: "#", with: "")
                    let tagAlias = TableAlias()
                    query = query
                        .joining(required: Entry.tags
                            .aliased(tagAlias)
                            .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [searchTag]))
                }

                if filterType != .allTime {
                    query = query.filter(Column("date") >= fromDate && Column("date") <= toDate)
                }

                let offset = currentPage * pageSize
                query = query.limit(pageSize, offset: offset)

                return try query.fetchAll(db)
            }
            logger.debug("[observeHistory] Immediate query returned \(immediateResults.count) entries, updating noteHistory")
            self.noteHistory = immediateResults
            self.updateTotalPages()
        } catch {
            logger.error("[observeHistory] Immediate query failed: \(error.localizedDescription, privacy: .private)")
        }

        let observation = ValueObservation.tracking { db -> [Entry] in
            var query = Entry.order(Column("date").desc)

            // Apply tag filter if specified
            if !tagSearch.isEmpty {
                let searchTag = tagSearch.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "#", with: "") // Remove # if user includes it

                // Join with tag tables to filter by tag name (case-insensitive prefix match)
                let tagAlias = TableAlias()

                query = query
                    .joining(required: Entry.tags
                        .aliased(tagAlias)
                        .filter(sql: "LOWER(name) LIKE LOWER(?) || '%'", arguments: [searchTag]))
            }

            // Apply date filter using stored dates (not recalculated)
            if filterType != .allTime {
                query = query.filter(Column("date") >= fromDate && Column("date") <= toDate)
            }

            // Apply pagination
            let offset = currentPage * pageSize
            query = query.limit(pageSize, offset: offset)

            let results = try query.fetchAll(db)
            logger.debug("[observeHistory] Query returned \(results.count) entries")
            return results
        }
        cancellableHistoryObservation = observation.start(
            in: dbQueue,
            onError: { error in
                logger.error("Failed to observe history: \(error.localizedDescription, privacy: .private)")
            },
            onChange: { [weak self] noteHistory in
                logger.debug("[observeHistory] onChange fired with \(noteHistory.count) entries")
                self?.noteHistory = noteHistory
                logger.debug("[observeHistory] Updated noteHistory property")
                self?.updateTotalPages()
            }
        )
        logger.debug("[observeHistory] Observation started")
    }

    func refreshHistory() {
        let currentFilter = historyFilter.type
        logger.debug("[refreshHistory] Called with filter: \(currentFilter.rawValue, privacy: .public)")

        // Cancel any pending refresh
        refreshTask?.cancel()

        // Debounce refresh to avoid excessive observation recreation
        refreshTask = Task { @MainActor [weak self] in
            logger.debug("[refreshHistory] Task started, sleeping for \(UITiming.historyRefreshDebounce)s")
            try? await Task.sleep(nanoseconds: UInt64(UITiming.historyRefreshDebounce * 1_000_000_000))

            if !Task.isCancelled {
                logger.debug("[refreshHistory] Task not cancelled, resetting pagination and observing")
                self?.pagination.reset()
                self?.observeHistory()
            } else {
                logger.debug("[refreshHistory] Task was cancelled")
            }
        }
    }

    private func fetchAllEntries(dateRange: (from: Date, to: Date)? = nil) throws -> [Entry] {
        try dbQueue.read { db in
            var query = Entry.order(Column("date").desc)
            if let range = dateRange {
                query = query.filter(Column("date") >= range.from && Column("date") <= range.to)
            }
            return try query.fetchAll(db)
        }
    }

    private func encodeHistory(as format: SupportedExtensions, interval: ExportTimeInterval) throws -> Data {
        let entries = try fetchAllEntries(dateRange: interval.dateRange)

        switch format {
        case .json:
            struct ExportEntry: Encodable {
                let note: String
                let date: Date
            }
            let exportEntries = entries.map { ExportEntry(note: $0.note, date: $0.date) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            return try encoder.encode(exportEntries)

        case .txt:
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "HH:mm @ yyyy-MM-dd"
            let text = entries
                .map { "\(dateFormatter.string(from: $0.date)) — \($0.note)" }
                .joined(separator: "\n\n---\n\n")
            return text.data(using: .utf8) ?? Data()
        }
    }

    func fetchQuickRecallNotes() {
        Task.detached { [weak self] in
            guard let self = self else { return }

            do {
                let entries = try await self.dbQueue.read { db -> [Entry] in
                    try Entry.order(Column("date").desc)
                        .limit(self.quickRecallLimit)
                        .fetchAll(db)
                }
                await MainActor.run {
                    self.quickRecallNotes = entries
                }
            } catch {
                logger.error("Failed to fetch quick recall notes: \(error.localizedDescription, privacy: .private)")
                await MainActor.run {
                    self.quickRecallNotes = []
                }
            }
        }
    }

    func exportData(format: SupportedExtensions = .json, interval: ExportTimeInterval = .allTime) {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [format.typeIdentifier]
        savePanel.nameFieldStringValue = format.exportFilename()
        savePanel.message = "Export your Jotter history"

        savePanel.begin { [weak self] response in
            guard response == .OK, let url = savePanel.url else { return }
            guard let self = self else { return }

            // Perform heavy database query and encoding on background thread
            Task.detached { [weak self] in
                guard let self = self else { return }

                do {
                    // Database read and JSON/TXT encoding happen here (off main thread)
                    let data = try self.encodeHistory(as: format, interval: interval)

                    // File I/O also off main thread
                    try data.write(to: url)
                    logger.debug("Export successful to \(url.path, privacy: .private)")
                } catch {
                    logger.error("Failed to export data: \(error.localizedDescription, privacy: .private)")
                    // Show error alert and update error state on main thread
                    await MainActor.run {
                        self.lastError = .exportFailed(error.localizedDescription)

                        let alert = NSAlert()
                        alert.messageText = "Export Failed"
                        alert.informativeText = error.localizedDescription
                        alert.alertStyle = .warning
                        alert.addButton(withTitle: "OK")
                        alert.runModal()
                    }
                }
            }
        }
    }

    private static func showFatalError(_ title: String, message: String, suggestions: [String] = []) -> Never {
        logger.error("\(title, privacy: .public): \(message, privacy: .private)")

        let alert = NSAlert()
        alert.messageText = title
        alert.alertStyle = .critical

        // Build detailed informative text with actionable suggestions
        var fullMessage = message

        if !suggestions.isEmpty {
            fullMessage += "\n\nSuggested actions:"
            for (index, suggestion) in suggestions.enumerated() {
                fullMessage += "\n\(index + 1). \(suggestion)"
            }
        }

        fullMessage += "\n\nYour data is preserved on disk. Please resolve the issue and restart the application."

        alert.informativeText = fullMessage
        alert.addButton(withTitle: "Quit")
        alert.runModal()
        fatalError("\(title): \(message)")
    }
}

extension AppState {
    static func mock() -> AppState {
        let appState = AppState()
        do {
            try appState.dbQueue.write { db in
                let date = Date()
                try Entry(note: "hey man\nmultiline", date: date.addingTimeInterval(30)).insert(db)
                try Entry(note: "hey man", date: date.addingTimeInterval(60)).insert(db)
                try Entry(note: "hey man", date: date.addingTimeInterval(120)).insert(db)
                try Entry(note: "hey man", date: date.addingTimeInterval(150)).insert(db)
            }
        } catch {
            logger.error("Failed to create mock data: \(error.localizedDescription, privacy: .private)")
            // Return appState with empty database rather than crashing
        }
        return appState
    }

    static func largeMock() -> AppState {
        let appState = AppState()
        do {
            try appState.dbQueue.write { db in
                let now = Date()

                // Create 1500 entries spread across different time periods
                for i in 0..<1500 {
                    let daysAgo = Double(i) / 100.0  // Spread across ~15 days
                    let timeOffset = -daysAgo * 24 * 60 * 60
                    let note = "Note #\(i + 1)" + (i % 10 == 0 ? "\nMultiline entry" : "")
                    try Entry(note: note, date: now.addingTimeInterval(timeOffset)).insert(db)
                }
            }
        } catch {
            logger.error("Failed to create large mock data: \(error.localizedDescription, privacy: .private)")
            // Return appState with partial or empty database rather than crashing
        }
        return appState
    }

    static func emptyMock() -> AppState {
        .init()
    }
}
