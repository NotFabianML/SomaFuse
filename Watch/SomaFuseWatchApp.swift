import SwiftUI

@main
struct SomaFuseWatchApp: App {
    @State private var summary = SummaryReceiver()

    var body: some Scene {
        WindowGroup {
            GlanceView(
                state: summary.state,
                canShowWeightOnFace: summary.canShowWeightOnFace,
                showsWeightOnFace: Binding(get: { summary.showsWeightOnFace }, set: summary.setShowsWeightOnFace)
            )
        }
    }
}
