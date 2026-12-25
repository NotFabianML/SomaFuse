import SwiftUI

struct ErrorLabel: View {
    let message: LocalizedStringResource

    var body: some View {
        Label { Text(message) } icon: { Image(systemName: "exclamationmark.circle") }
            .foregroundStyle(.red)
            .onChange(of: String(localized: message), initial: true) { _, text in AccessibilityNotification.Announcement(text).post() }
    }
}
