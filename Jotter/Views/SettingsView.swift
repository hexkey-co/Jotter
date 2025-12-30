//
//  SettingsView.swift
//  Test
//
//  Created by José Duarte on 05/01/2025.
//

import SwiftUI
import KeyboardShortcuts
import UniformTypeIdentifiers

struct SettingsView: View {

    @StateObject var appState: AppState

    @State private var fontPickerDelegate: FontPickerDelegate?
    @State private var exportFormat: SupportedExtensions = .json
    @State private var exportIntervalType: ExportIntervalType = .allTime
    @State private var customFromDate: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    @State private var customToDate: Date = Date()

    enum ExportIntervalType: String, CaseIterable {
        case allTime = "All Time"
        case last24Hours = "Last 24 Hours"
        case yesterday = "Yesterday"
        case last7Days = "Last 7 Days"
    }

    private var exportInterval: ExportTimeInterval {
        .custom(from: customFromDate, to: customToDate)
    }

    private func updateDatesForInterval(_ interval: ExportIntervalType) {
        let now = Date()
        let calendar = Calendar.current

        switch interval {
        case .allTime:
            customFromDate = Date.distantPast
            customToDate = Date.distantFuture
        case .last24Hours:
            customFromDate = now.addingTimeInterval(-24 * 60 * 60)
            customToDate = now
        case .yesterday:
            let startOfToday = calendar.startOfDay(for: now)
            customFromDate = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
            customToDate = startOfToday
        case .last7Days:
            customFromDate = now.addingTimeInterval(-7 * 24 * 60 * 60)
            customToDate = now
        }
    }

    var body: some View {
            VStack(alignment: .leading) {
                VStack(alignment: .leading) {
                    Text("Settings").font(.headline)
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

                        Picker("Interval:", selection: $exportIntervalType) {
                            ForEach(ExportIntervalType.allCases, id: \.self) { interval in
                                Text(interval.rawValue).tag(interval)
                            }
                        }
                        .fixedSize()
                        .onChange(of: exportIntervalType) { _, newValue in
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
