import GRDB
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "MigrationV3")

enum MigrationV3_CleanupTagPunctuation {
    @Sendable static func migrate(_ db: Database) throws {
        let tagCountBefore = try Tag.fetchCount(db)
        let entryCountBefore = try Entry.fetchCount(db)
        logger.info("Starting tag cleanup with \(tagCountBefore) tags and \(entryCountBefore) entries")

        logger.info("Cleaning up trailing non-alphanumeric characters from existing tags")

        let tags = try Tag.fetchAll(db)

        for tag in tags {
            var cleanedName = tag.name

            while !cleanedName.isEmpty {
                let lastChar = cleanedName.last!
                if lastChar.isLetter || lastChar.isNumber || lastChar.unicodeScalars.contains(where: { $0.properties.isEmoji }) {
                    break
                }
                cleanedName.removeLast()
            }

            guard !cleanedName.isEmpty && cleanedName != tag.name else { continue }

            if let existingTag = try Tag.filter(Column("name") == cleanedName).fetchOne(db) {
                logger.info("Merging tag '\(tag.name, privacy: .private)' into existing '\(cleanedName, privacy: .private)'")

                guard let oldTagId = tag.id, let newTagId = existingTag.id else { continue }
                let entryTags = try EntryTag.filter(Column("tagId") == oldTagId).fetchAll(db)

                for entryTag in entryTags {
                    let newEntryTag = EntryTag(entryId: entryTag.entryId, tagId: newTagId)
                    do {
                        try newEntryTag.insert(db)
                    } catch {
                        if !error.localizedDescription.contains("UNIQUE constraint") {
                            logger.warning("Unexpected error creating entry-tag association during migration: \(error.localizedDescription, privacy: .private)")
                        }
                    }
                }
                try tag.delete(db)
            } else {
                logger.info("Renaming tag '\(tag.name, privacy: .private)' to '\(cleanedName, privacy: .private)'")
                try db.execute(sql: "UPDATE tag SET name = ? WHERE id = ?", arguments: [cleanedName, tag.id])
            }
        }
        
        let entryCountAfter = try Entry.fetchCount(db)
        guard entryCountBefore == entryCountAfter else {
            let error = "CRITICAL: Entry count changed during tag cleanup! Before: \(entryCountBefore), After: \(entryCountAfter)"
            logger.fault("\(error)")
            throw AppError.saveFailed(error)
        }

        let tagCountAfter = try Tag.fetchCount(db)
        logger.info("Tag cleanup completed, entries preserved: \(entryCountAfter), tags: \(tagCountBefore) → \(tagCountAfter)")
        logger.info("Tag punctuation cleanup complete")
    }
}
