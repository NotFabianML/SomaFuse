import SwiftUI

struct ProfileSetupCard: View {
    let model: AppModel
    let setUp: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Set up your profile").font(.headline)
                Spacer()
                Button("Dismiss", systemImage: "xmark") { model.dismissProfileSetup() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(.rect)
                    .foregroundStyle(.mutedText)
                    .accessibilityIdentifier("profile-setup-dismiss")
            }
            Text("Add \(missingList) to see body composition estimates.")
                .font(.subheadline)
                .foregroundStyle(.mutedText)
            Button { setUp() } label: { Text("Set up").foregroundStyle(.onBody) }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("profile-setup")
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profile-setup-card")
    }

    private var missingList: String {
        ListFormatter.localizedString(byJoining: model.missingProfileFields.map { String(localized: $0.name) })
    }
}

private extension AppModel.ProfileField {
    var name: LocalizedStringResource {
        switch self {
        case .height: "height"
        case .birthDate: "birth date"
        case .sex: "sex"
        }
    }
}

struct ProfileSetupSheet: View {
    let model: AppModel
    let done: () -> Void
    @State private var editor: ProfileEditor?

    var body: some View {
        NavigationStack {
            Form { AboutYouSection(model: model, editing: $editor) }
                .profileEditorSheet(model: model, editing: $editor)
                .navigationTitle("Set up your profile")
                .navigationBarTitleDisplayMode(.inline)
                .sectionAccent(Accent.today)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: done).accessibilityIdentifier("profile-setup-done")
                    }
                }
        }
    }
}
