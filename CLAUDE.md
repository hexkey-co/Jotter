# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Jotter is a macOS 15+ menubar application that provides a floating note window with keyboard shortcuts. It's built with SwiftUI and AppKit, using GRDB for local SQLite database storage. The app runs as a background utility (LSUIElement) without a dock icon.

## Build & Development

### Requirements
- Xcode 16.2+
- macOS 15.0+
- Swift Package Manager dependencies:
  - GRDB Query 0.10.1 (database)
  - KeyboardShortcuts 2.2.4 (keyboard shortcut management)

### Building
Open `Jotter.xcodeproj` in Xcode and build with one of the available schemes:
- **Jotter (Debug)**: Standard debug build with persistent database
- **Jotter (Debug - reset DB)**: Debug build with `RESET_DEBUG_DB=true` environment variable set, which resets the database on launch

The project uses FileSystemSynchronizedRootGroup (Xcode 16.2 feature) for automatic file tracking.

### Database Location
- Debug: `~/Library/Application Support/Jotter/notes_debug.sqlite`
- Release: `~/Library/Application Support/Jotter/notes.sqlite`

### Database Reset (Debug Only)
The app supports database reset via the `RESET_DEBUG_DB` environment variable (set to "1" or "true"). This is configured in the "Jotter (Debug - reset DB)" scheme and only works in DEBUG builds to prevent accidental production data loss.

## Architecture

### Core Components

**AppState** (`AppState.swift`)
- Central state manager using `@ObservableObject`
- Manages GRDB database queue and all database operations
- Handles note content, history, filtering, and pagination
- Error handling via unified `AppError` type
- Mock factories for testing: `mock()`, `largeMock()`, `emptyMock()`

**WindowManager** (`Windows/WindowManager.swift`)
- Manages three window types: note, history, and settings
- Handles window visibility and focus
- Persists note window position via `@AppStorage`

**AppDelegate** (`AppDelegate.swift`)
- Menu bar (NSStatusItem) setup and management
- Export menu hierarchy with predefined and custom intervals
- Local event monitor for keyboard shortcuts (Esc to close windows)
- KeyboardShortcuts integration for global hotkeys

**Entry** (`Views/Entry.swift`)
- Main data model conforming to GRDB's `PersistableRecord` protocol
- Database schema: `id` (UUID), `date` (datetime), `note` (text)
- Includes SwiftUI view component with copy/delete actions

### Window Types

All windows inherit from `FloatingNSWindow` which provides:
- Panel-level floating behavior
- Custom close/miniaturize settings
- Non-activating policy

1. **NoteWindow**: Main note input with save on Cmd+Return
2. **HistoryWindow**: Searchable history with filtering and pagination
3. **SettingsWindow**: Font selection and keyboard shortcut configuration
4. **CustomIntervalWindow**: Date range picker for custom exports

### Data Flow

1. User inputs text in NoteWindow
2. AppState saves to GRDB database
3. ValueObservation triggers history refresh
4. HistoryWindow updates via Combine publishers
5. Export operations read from database and encode to JSON/TXT

### Models

**AppError** (`Models/AppError.swift`)
- Unified error type: `.saveFailed(String)`, `.exportFailed(String)`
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
- `KeyboardShortcuts.Name.showNotes` - Show note window (configurable in settings)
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
