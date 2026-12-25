import SwiftUI

struct RootView: View {
    let model: AppModel

    var body: some View {
        TabView {
            Tab("Today", systemImage: "scalemass") {
                TodayView(model: model)
            }
            Tab("Trends", systemImage: "chart.xyaxis.line") {
                TrendsView(model: model)
            }
            Tab("Lab", systemImage: "flask") {
                LabView(model: model)
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                ProfileView(model: model)
            }
        }
        .tint(Color.body)
    }
}
