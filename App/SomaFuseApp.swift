import SwiftUI

@main
struct SomaFuseApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ScrollView {
                    ContentUnavailableView("No measurements yet", systemImage: "scalemass")
                        .frame(maxWidth: .infinity)
                }
                .defaultScrollAnchor(.center, for: .alignment)
                .navigationTitle("Today")
            }
        }
    }
}
