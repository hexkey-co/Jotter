//
//  SettingsView.swift
//  Jotter
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI
import KeyboardShortcuts
import UniformTypeIdentifiers
import ServiceManagement
import OSLog

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.jotter", category: "SettingsView")

struct SettingsView: View {

    @StateObject var appState: AppState

    /// Mirrors the system's login item, which the user can also change in System Settings.
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @State private var exportFormat: SupportedExtensions = .json
    @State private var exportFilterType: HistoryFilterType = .allTime
    @State private var customFromDate: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
    @State private var customToDate: Date = Date()
    @State private var quickRecallLimitText: String = ""
    @State private var showResetConfirmation: Bool = false

    private var isQuickRecallLimitValid: Bool {
        guard let value = Int(quickRecallLimitText) else { return false }
        return (3...50).contains(value)
    }

    private var exportInterval: ExportTimeInterval {
        switch exportFilterType {
        case .allTime:
            return .allTime
        case .last24Hours:
            return .last24Hours
        case .yesterday:
            return .yesterday
        case .last7Days:
            return .last7Days
        case .custom:
            return .custom(from: customFromDate, to: customToDate)
        }
    }

    private func updateDatesForInterval(_ filterType: HistoryFilterType) {
        guard let range = filterType.dateRange(from: customFromDate, to: customToDate) else { return }
        customFromDate = range.from
        customToDate = range.to
    }

    private func setOpenAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            logger.error("Failed to change the login item: \(error.localizedDescription, privacy: .private)")
        }
        openAtLogin = SMAppService.mainApp.status == .enabled
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // MARK: - General Section
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("General").font(.headline)
                        Spacer()
                        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
                           let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
                            Text("Version \(version) (Build \(build))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Toggle("Open at Login", isOn: .init(get: { openAtLogin }, set: setOpenAtLogin))
                        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                            openAtLogin = SMAppService.mainApp.status == .enabled
                        }
                }

                Divider()

                // MARK: - Appearance Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Appearance").font(.headline)
                    FontSelectionView(
                        selectedFont: appState.noteFont,
                        prefixText: "Note Font —"
                    )
                    // TODO: Add font settings for other views (history entries, quick recall, etc.)
                }

                Divider()

                // MARK: - Quick Recall Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Recall").font(.headline)
                    HStack {
                        Text("Number of notes")
                        Spacer()
                        TextField("", text: $quickRecallLimitText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(isQuickRecallLimitValid || quickRecallLimitText.isEmpty ? .primary : .red)
                            .onAppear {
                                quickRecallLimitText = "\(appState.quickRecallLimit)"
                            }
                            .onChange(of: quickRecallLimitText) { _, newValue in
                                if let value = Int(newValue), (3...50).contains(value) {
                                    appState.quickRecallLimit = value
                                }
                            }
                            .onChange(of: appState.quickRecallLimit) { _, newValue in
                                // Sync text field when value changes externally
                                if quickRecallLimitText != "\(newValue)" {
                                    quickRecallLimitText = "\(newValue)"
                                }
                            }
                    }
                    Text("Shows the last few notes in a quick popup window (3-50)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                // MARK: - Keyboard Shortcuts Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Keyboard Shortcuts").font(.headline)

                    HStack {
                        Text("Show Window")
                        Spacer()
                        KeyboardShortcuts.Recorder(for: .showNotes)
                    }
                    HStack {
                        Text("Quick Recall")
                        Spacer()
                        KeyboardShortcuts.Recorder(for: .quickRecall)
                    }
                    HStack {
                        Text("History")
                        Spacer()
                        KeyboardShortcuts.Recorder(for: .showHistory)
                    }
                }

                Divider()

                // MARK: - Export History Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Export History").font(.headline)

                    HStack {
                        Picker("Format:", selection: $exportFormat) {
                            Text(".json").tag(SupportedExtensions.json)
                            Text(".txt").tag(SupportedExtensions.txt)
                        }
                        .fixedSize()

                        Picker("Interval:", selection: $exportFilterType) {
                            ForEach(HistoryFilterType.allCases, id: \.self) { filter in
                                Text(filter.rawValue).tag(filter)
                            }
                        }
                        .fixedSize()
                        .onChange(of: exportFilterType) { _, newValue in
                            updateDatesForInterval(newValue)
                        }
                    }

                    if exportFilterType == .custom {
                        VStack(alignment: .leading, spacing: 8) {
                            DatePicker("From:", selection: $customFromDate, displayedComponents: [.date, .hourAndMinute])
                            DatePicker("To:", selection: $customToDate, displayedComponents: [.date, .hourAndMinute])
                        }
                    }

                    Button("Export") {
                        appState.exportData(format: exportFormat, interval: exportInterval)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider()

                // MARK: - Export Database Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Export Database").font(.headline)

                    Button("Export") {
                        appState.exportDatabase()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("Export the raw SQLite database file for backup or external use")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                // MARK: - Advanced Section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Advanced").font(.headline)

                    Button("Reset Settings") {
                        showResetConfirmation = true
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("Reset font, keyboard shortcuts, and other settings to defaults")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .frame(width: 500)
        .alert("Reset Settings?", isPresented: $showResetConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                appState.resetSettings()
            }
        } message: {
            Text("This will reset font, keyboard shortcuts, and quick recall limit to their default values. This action cannot be undone.")
        }
    }
}


#Preview {
    SettingsView(appState: .mock())
}
