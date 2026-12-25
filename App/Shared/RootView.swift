import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        TabView {
            Tab("Today", systemImage: "scalemass") {
                TodayView(model: model)
            }
            Tab("Lab", systemImage: "flask") {
                LabView(model: model)
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                ProfileView(model: model)
            }
        }
    }
}
