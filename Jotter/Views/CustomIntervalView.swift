//
//  CustomIntervalView.swift
//  Jotter
//
//  Created by José Duarte on 30/12/2025.
//

import SwiftUI

struct CustomIntervalView: View {
    @StateObject var appState: AppState
    let format: SupportedExtensions
    let onExport: (Date, Date) -> Void
    let onCancel: () -> Void

    @State private var fromDate: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
    @State private var toDate: Date = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Custom Time Interval")
                .font(.headline)

            VStack(alignment: .leading, spacing: 12) {
                DatePicker("From:", selection: $fromDate, displayedComponents: [.date, .hourAndMinute])
                DatePicker("To:", selection: $toDate, displayedComponents: [.date, .hourAndMinute])
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    onCancel()
                }
                .keyboardShortcut(.cancelAction)

                Button("Export") {
                    onExport(fromDate, toDate)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 350)
    }
}
