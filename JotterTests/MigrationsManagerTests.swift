//
//  MigrationsManagerTests.swift
//  JotterTests
//

import XCTest
import GRDB
@testable import Jotter

final class MigrationsManagerTests: XCTestCase {
    private var directory: URL!
    private var dbQueue: DatabaseQueue!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        dbQueue = try DatabaseQueue(path: directory.appendingPathComponent("notes.sqlite").path)
        try MigrationsManager.migrate(dbQueue)
        try Queries.saveNote(content: "keep me #safe", in: dbQueue)
    }

    override func tearDownWithError() throws {
        try dbQueue.close()
        try FileManager.default.removeItem(at: directory)
    }

    private var fileNames: [String] {
        get throws { try FileManager.default.contentsOfDirectory(atPath: directory.path) }
    }

    func testFailedMigrationRestoresTheDatabase() throws {
        var migrator = DatabaseMigrator()
        // Commits, so only the backup can bring the notes back
        migrator.registerMigration("deletesNotes") { try $0.execute(sql: "DELETE FROM entry") }
        migrator.registerMigration("fails") { _ in throw CocoaError(.featureUnsupported) }

        XCTAssertThrowsError(try MigrationsManager.migrate(dbQueue, using: migrator))

        XCTAssertEqual(try Queries.fetchAllEntries(dateRange: nil, in: dbQueue).map(\.note), ["keep me #safe"])
        XCTAssertEqual(try fileNames, ["notes.sqlite"])
    }

    func testBackupHoldsTheNotesWhileMigrating() throws {
        let backupPath = dbQueue.path + ".backup"
        nonisolated(unsafe) var notesInBackup: Int?
        var migrator = DatabaseMigrator()
        migrator.registerMigration("readsBackup") { _ in
            notesInBackup = try DatabaseQueue(path: backupPath).read { try Jotter.Entry.fetchCount($0) }
        }

        try MigrationsManager.migrate(dbQueue, using: migrator)

        XCTAssertEqual(notesInBackup, 1)
        XCTAssertEqual(try Queries.fetchAllEntries(dateRange: nil, in: dbQueue).count, 1)
        XCTAssertEqual(try fileNames, ["notes.sqlite"])
    }
}
