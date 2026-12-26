import SwiftUI

@main
struct SomaFuseApp: App {
    @State private var model = AppModel(directory: StoreLocation.directory)
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .task { await model.load() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await model.resumeHealth() } }
                }
        }
    }
}
