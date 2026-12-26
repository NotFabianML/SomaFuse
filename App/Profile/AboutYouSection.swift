import enum SomaFuseCore.BiologicalSex
import SomaFuseStorage
import SwiftUI

struct AboutYouSection: View {
    let model: AppModel
    @State private var editingHeight = false
    @State private var editingBirthDate = false
    @State private var sexFailed = false

    var body: some View {
        Section {
            Button { editingHeight = true } label: {
                LabeledContent("Height") { heightText }
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("edit-height")
            Button { editingBirthDate = true } label: {
                LabeledContent("Birth date") { birthDateText }
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("edit-birth-date")
            Picker("Sex", selection: sexBinding) {
                Text("Not set").tag(BiologicalSex?.none)
                Text("Female").tag(BiologicalSex?.some(.female))
                Text("Male").tag(BiologicalSex?.some(.male))
            }
            .accessibilityIdentifier("sex-picker")
        } header: {
            Text("About you").foregroundStyle(.tint)
        } footer: {
            if sexFailed {
                ErrorLabel(message: "Sex could not be saved. Try again.")
            } else {
                Text("Used only on this iPhone to calculate estimates.").foregroundStyle(.mutedText)
            }
        }
        .sheet(isPresented: $editingHeight) {
            HeightEntryView(
                current: model.heightCentimeters,
                save: { centimeters in
                    try await model.saveHeight(centimeters)
                    editingHeight = false
                },
                cancel: { editingHeight = false }
            )
        }
        .sheet(isPresented: $editingBirthDate) {
            BirthDateEntryView(
                current: model.birthDate,
                save: { birthDate in
                    try await model.saveBirthDate(birthDate)
                    editingBirthDate = false
                },
                cancel: { editingBirthDate = false }
            )
        }
    }

    @ViewBuilder
    private var heightText: some View {
        if let centimeters = model.heightCentimeters {
            HeightText(centimeters: centimeters)
        } else {
            Text("Not set")
        }
    }

    @ViewBuilder
    private var birthDateText: some View {
        if let birthDate = model.birthDate {
            Text(birthDate, format: BirthDateEntryView.displayStyle)
        } else {
            Text("Not set")
        }
    }

    private var sexBinding: Binding<BiologicalSex?> {
        Binding(
            get: { model.sex },
            set: { sex in
                Task {
                    do {
                        try await model.saveSex(sex)
                        sexFailed = false
                    } catch {
                        sexFailed = true
                    }
                }
            }
        )
    }
}
