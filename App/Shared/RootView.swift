import SwiftUI

enum AppTab: Hashable {
    case today
    case trends
    case lab
    case profile
}

struct RootView: View {
    let model: AppModel
    @State private var selection = AppTab.today
    @AppStorage(DisplayUnit.storageKey) private var displayUnit = DisplayUnit.localeDefault

    var body: some View {
        TabView(selection: $selection) {
            Tab("Today", systemImage: "scalemass", value: AppTab.today) {
                TodayView(model: model, showTrends: { selection = .trends })
            }
            Tab("Trends", systemImage: "chart.xyaxis.line", value: AppTab.trends) {
                TrendsView(model: model)
            }
            Tab("Lab", systemImage: "flask", value: AppTab.lab) {
                LabView(model: model)
            }
            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView(model: model)
            }
        }
        .tint(Color.body)
        .environment(\.displayUnit, displayUnit)
    }
}
