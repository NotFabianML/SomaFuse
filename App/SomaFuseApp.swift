import SwiftUI

@main
struct SomaFuseApp: App {
    @State private var model = TodayModel(directory: StoreLocation.directory)

    var body: some Scene {
        WindowGroup {
            TodayView(model: model)
                .task { await model.load() }
        }
    }
}
