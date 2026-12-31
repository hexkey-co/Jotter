# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Jotter is a macOS 15+ menubar application that provides a floating note window with keyboard shortcuts. It's built with SwiftUI and AppKit, using GRDB for local SQLite database storage. The app runs as a background utility (LSUIElement) without a dock icon.

## Build & Development

### Requirements
- Xcode 16.2+
- macOS 15.0+
- Swift Package Manager dependencies:
  - GRDB 7 (database)
  - KeyboardShortcuts 2 (keyboard shortcut management)

### Building
Open `Jotter.xcodeproj` in Xcode and build with one of the available schemes:
- **Jotter**: Standard debug build with persistent database
- **Jotter (Reset DB)**: Debug build with `RESET_DEBUG_DB=true` environment variable set, which resets the database on launch

The project uses FileSystemSynchronizedRootGroup (Xcode 16.2 feature) for automatic file tracking.

### Database Location
The app is sandboxed, so these are under `~/Library/Containers/io.github.jmg-duarte.Jotter/Data/`:
- Debug: `Library/Application Support/Jotter/notes_debug.sqlite`
- Release: `Library/Application Support/Jotter/notes.sqlite`

Changing the bundle identifier or removing the sandbox moves this folder and leaves existing notes behind.

### Scripts
- `Scripts/build-release.sh`: Release build and zip in `build/`
- `Scripts/bump-version.sh`: version and build number

### Database Reset (Debug Only)
The app supports database reset via the `RESET_DEBUG_DB` environment variable (set to "1" or "true"). This is configured in the "Jotter (Reset DB)" scheme and only works in DEBUG builds to prevent accidental production data loss.

## Architecture

### Core Components

**AppState** (`AppState.swift`)
- Central state manager using `@ObservableObject`
- Delegates database operations to `DatabaseManager` and `Queries`
- Handles note content, history, filtering, and pagination
- Error handling via unified `AppError` type
- Mock factories for tests and previews, on an in-memory database: `mock()`, `largeMock()`, `emptyMock()`

**DatabaseManager** (`DB/DatabaseManager.swift`)
- Manages GRDB database queue lifecycle
- Handles database file location and initialization
- Implements debug-only database reset via `RESET_DEBUG_DB` environment variable
- Creates application support directory structure

**MigrationsManager** (`DB/MigrationsManager.swift`)
- Orchestrates all database schema migrations
- Automatic backup/restore on migration failure to prevent data loss
- Registers individual migration modules from `DB/Migrations/`
- Backs up through SQLite's backup API; never copy or replace the files of an open database

**Queries** (`DB/Queries.swift`)
- Provides the database query interface used by AppState
- All database read/write operations go through this module
- Handles complex queries with filtering, pagination, and tag search
- Methods include: `saveNote`, `deleteEntry`, `fetchHistory`, `historyObservation`, `fetchQuickRecallNotes`, `fetchAllEntries`, `fetchTotalPages`

**WindowManager** (`Windows/WindowManager.swift`)
- Manages four windows: note, history, quick recall, and settings
- Handles window visibility and focus
- Windows persist their frames with `setFrameAutosaveName`

**AppDelegate** (`AppDelegate.swift`)
- Menu bar (NSStatusItem) setup and management
- Export menu hierarchy with predefined and custom intervals
- Local event monitor for keyboard shortcuts (Esc to close windows)
- KeyboardShortcuts integration for global hotkeys

**Entry** (`Models/Entry.swift`)
- Main data model conforming to GRDB's `PersistableRecord` protocol
- Database schema: `id` (UUID), `date` (datetime), `note` (text)

### Window Types

All windows float above other apps. The borderless ones (note and quick recall) inherit from `FloatingNSWindow`, which lets them take keyboard focus.

1. **NoteWindow**: Main note input with save on Cmd+Return
2. **HistoryWindow**: Searchable history with filtering and pagination
3. **QuickRecallWindow**: Most recent notes, hidden when it loses focus
4. **SettingsWindow**: Font selection and keyboard shortcut configuration
5. **CustomIntervalWindow**: Date range picker for custom exports

### Data Flow

1. User inputs text in NoteWindow
2. AppState saves to GRDB database
3. ValueObservation triggers history refresh
4. HistoryWindow updates via Combine publishers
5. Export operations read from database and encode to JSON/TXT

### Models

**AppError** (`Models/AppError.swift`)
- Unified error type: `.saveFailed(String)`, `.exportFailed(String)`, `.deleteFailed(String)`
- Implements `LocalizedError` with recovery suggestions

**HistoryFilterType** (`Models/HistoryFilterType.swift`)
- Time-based filtering: `.allTime`, `.last24Hours`, `.yesterday`, `.last7Days`, `.custom`

**ExportTimeInterval** (`Models/ExportTimeInterval.swift`)
- Export time ranges with `dateRange` computed property

**SupportedExtensions** (`Models/SupportedExtensions.swift`)
- Export formats: `.json`, `.txt`
- UTType mappings and filename generation

### Keyboard Shortcuts

Global shortcuts use sindresorhus/KeyboardShortcuts package:
- `showNotes`, `quickRecall` and `showHistory` in `KeyboardShortcuts++.swift` (configurable in settings)
- Esc - Close current window (local event monitor)

### Logging

Uses OSLog throughout:
```swift
private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "CategoryName")
```

## Code Patterns

### Font Management
AppState uses a pattern to sync NSFont with AppStorage:
- `@AppStorage` stores font name and size
- `@Published _noteFont` holds actual NSFont
- `noteFont` computed Binding syncs between them

### Database Observation
GRDB ValueObservation with weak self captures:
```swift
let observation = ValueObservation.tracking { [weak self] db -> [Entry] in
    // query logic
}
cancellable = observation.start(in: dbQueue, onError: {...}, onChange: {...})
```

### Export Architecture
Data-driven export menu using `ExportConfig` objects as `representedObject` on NSMenuItems, eliminating duplicate handler methods.

### Safe Window Display
WindowManager uses a pattern to safely show windows, preserving position and handling key window state.

### Database Migrations
Each schema migration is in a separate file under `DB/Migrations/` for easy review:
- `MigrationV1_CreateEntryTable.swift` - Initial schema with entry table
- `MigrationV2_CreateTagTables.swift` - Adds tag and entryTag junction tables
- `MigrationV3_CleanupTagPunctuation.swift` - Normalizes tag names by removing trailing punctuation
- `MigrationV4_NormalizeUUIDsToText.swift` - Converts BLOB UUIDs to TEXT format and re-indexes tags
- `MigrationV5_FixMissingTagAssociations.swift` - Recreates missing links between entries and tags

All migrations follow safety principles:
- Never delete user data
- Automatic backup before migration
- Automatic rollback on failure
- Entry count validation before/after
- Extensive logging for debugging
