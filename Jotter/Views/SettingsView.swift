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

struct SettingsView: View {

    @StateObject var appState: AppState

    @AppStorage("openAtLogin") private var openAtLogin = false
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
        guard let range = filterType.dateRange(from: customFromDate, to: customToDate) else {
            customFromDate = Date.distantPast
            customToDate = Date.distantFuture
            return
        }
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
            // Revert the toggle if registration fails
            openAtLogin = !enabled
        }
    }

    var body: some View {
            VStack(alignment: .leading) {
                VStack(alignment: .leading) {
                    HStack {
                        Text("General").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
                           let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String {
                            Text("Version \(version) (Build \(build))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Toggle("Open at Login", isOn: $openAtLogin)
                        .onChange(of: openAtLogin) { _, newValue in
                            setOpenAtLogin(newValue)
                        }
                }

                Divider()

                VStack(alignment: .leading) {
                    Text("Appearance").font(.headline)
                    FontSelectionView(
                        selectedFont: appState.noteFont,
                        prefixText: "Note Font —"
                    )
                }

                Divider()

                VStack(alignment: .leading) {
                    Text("Shortcuts").font(.headline)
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

                VStack(alignment: .leading) {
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

                VStack(alignment: .leading) {
                    Text("Export").font(.headline)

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

                    HStack {
                        DatePicker("From:", selection: $customFromDate, displayedComponents: [.date, .hourAndMinute])
                        DatePicker("To:", selection: $customToDate, displayedComponents: [.date, .hourAndMinute])
                    }

                    Button("Export History") {
                        appState.exportData(format: exportFormat, interval: exportInterval)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider()

                VStack(alignment: .leading) {
                    Text("Advanced").font(.headline)

                    Button("Export Database") {
                        appState.exportDatabase()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("Export the raw SQLite database file for backup or external use")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Divider()
                        .padding(.vertical, 8)

                    Button("Reset Settings") {
                        showResetConfirmation = true
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text("Reset font, keyboard shortcuts, and other settings to defaults")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
        }
        .padding(EdgeInsets.init(top: 12.0, leading: 16.0, bottom: 16.0, trailing: 16.0))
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
