import SwiftUI

@main
struct SomaFuseApp: App {
    @State private var model = AppModel(directory: StoreLocation.directory)

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .task { await model.load() }
        }
    }
}
