import SomaFuseCore
import SwiftUI

struct BirthDateEntryView: View {
    static let displayStyle = Date.FormatStyle(date: .long, time: .omitted, timeZone: .gmt)

    let current: Date?
    let save: @MainActor (Date?) async throws -> Void
    let cancel: () -> Void

    @State private var date = Calendar.utc.date(byAdding: .year, value: -30, to: .now) ?? .now
    @State private var message: LocalizedStringResource?
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Birth date", selection: $date, in: Self.range, displayedComponents: .date)
                        .datePickerStyle(.wheel)
                        .environment(\.timeZone, .gmt)
                        .accessibilityIdentifier("birth-date-picker")
                        .disabled(isSaving)
                    if current != nil {
                        Button("Remove birth date", role: .destructive) { Task { await submit(nil) } }
                            .disabled(isSaving)
                            .accessibilityIdentifier("birth-date-remove")
                    }
                } footer: {
                    if let message {
                        ErrorLabel(message: message)
                    } else {
                        Text("Optional. Used only to compute research estimates in Lab.")
                    }
                }
            }
            .navigationTitle("Birth date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: cancel).disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await submit(date) } }
                        .disabled(isSaving)
                        .accessibilityIdentifier("birth-date-save")
                }
            }
            .interactiveDismissDisabled(isSaving)
            .onAppear { if let current { date = current } }
        }
    }

    private static var range: ClosedRange<Date> {
        let today = Calendar.utc.startOfDay(for: .now)
        let oldest = Calendar.utc.date(byAdding: .year, value: -ProfileInputs.maximumAgeYears, to: today) ?? today
        return oldest...today
    }

    private func submit(_ birthDate: Date?) async {
        isSaving = true
        message = nil
        defer { isSaving = false }
        do {
            try await save(birthDate)
        } catch {
            message = "Birth date could not be saved. Try again."
        }
    }
}

private extension Calendar {
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
}
