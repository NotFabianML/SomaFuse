import enum SomaFuseCore.BiologicalSex
import SomaFuseStorage
import SwiftUI

enum ProfileEditor: Identifiable {
    case height
    case birthDate

    var id: Self { self }
}

struct AboutYouSection: View {
    let model: AppModel
    @Binding var editing: ProfileEditor?
    @State private var sexFailed = false

    var body: some View {
        Section {
            Button { editing = .height } label: {
                LabeledContent("Height") { disclosure { heightText } }
            }
            .foregroundStyle(.primary)
            .accessibilityIdentifier("edit-height")
            Button { editing = .birthDate } label: {
                LabeledContent("Birth date") { disclosure { birthDateText } }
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
    }

    private func disclosure(@ViewBuilder _ value: () -> some View) -> some View {
        HStack(spacing: 4) {
            value().foregroundStyle(.tint)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.mutedText)
                .accessibilityHidden(true)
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

extension View {
    func profileEditorSheet(model: AppModel, editing: Binding<ProfileEditor?>) -> some View {
        sheet(item: editing) { editor in
            switch editor {
            case .height:
                HeightEntryView(
                    current: model.heightCentimeters,
                    save: { centimeters in
                        try await model.saveHeight(centimeters)
                        editing.wrappedValue = nil
                    },
                    cancel: { editing.wrappedValue = nil }
                )
            case .birthDate:
                BirthDateEntryView(
                    current: model.birthDate,
                    save: { birthDate in
                        try await model.saveBirthDate(birthDate)
                        editing.wrappedValue = nil
                    },
                    cancel: { editing.wrappedValue = nil }
                )
            }
        }
    }
}
