import SwiftUI

struct DisclaimerText: View {
    var text: LocalizedStringKey = "For personal wellness only. Readings and estimates are not diagnoses."

    var body: some View {
        Text(text)
            .foregroundStyle(.mutedText)
    }
}
