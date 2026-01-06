//
//  SettingsView.swift
//  Test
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
                    Text("General").font(.headline)
                    Toggle("Open at Login", isOn: $openAtLogin)
                        .onChange(of: openAtLogin) { _, newValue in
                            setOpenAtLogin(newValue)
                        }
                }

                Divider()
                    .padding(.bottom)

                VStack(alignment: .leading) {
                    Text("Appearance").font(.headline)
                    FontSelectionView(
                        selectedFont: appState.noteFont,
                        prefixText: "Note Font —"
                    )
                }

                Divider()
                    .padding(.bottom)

                VStack(alignment: .leading) {
                    Text("Shortcuts").font(.headline)
                    HStack {
                        Text("Show Window")
                        Spacer()
                        KeyboardShortcuts.Recorder(for: .showNotes)
                    }
                }

                Divider()
                    .padding(.bottom)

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
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
        }.padding()
    }
}


#Preview {
    SettingsView(appState: .mock())
}
