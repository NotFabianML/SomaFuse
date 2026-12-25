import SwiftUI

struct ErrorLabel: View {
    let message: LocalizedStringResource

    var body: some View {
        Label { Text(message) } icon: { Image(systemName: "exclamationmark.circle") }
            .foregroundStyle(.red)
            .onAppear { AccessibilityNotification.Announcement(String(localized: message)).post() }
    }
}
