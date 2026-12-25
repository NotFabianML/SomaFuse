import SwiftUI

struct StoreStateView<Content: View>: View {
    let state: AppModel.State
    @ViewBuilder let content: () -> Content

    var body: some View {
        switch state {
        case .loading:
            ProgressView()
        case .unavailable:
            ContentUnavailableView(
                "History unavailable",
                systemImage: "exclamationmark.triangle",
                description: Text("Local storage could not be opened. Existing readings were not changed.")
            )
        case .ready:
            content()
        }
    }
}
