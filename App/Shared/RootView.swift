import SwiftUI

enum AppTab: Hashable {
    case today
    case trends
    case lab
    case profile
}

extension AppTab {
    var accent: Color {
        switch self {
        case .today: Accent.today
        case .trends: Accent.trends
        case .lab: Accent.lab
        case .profile: Accent.profile
        }
    }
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
                TrendsView(model: model, showToday: { selection = .today })
            }
            Tab("Lab", systemImage: "flask", value: AppTab.lab) {
                LabView(model: model)
            }
            Tab("Profile", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView(model: model)
            }
        }
        .tint(selection.accent)
        .environment(\.displayUnit, displayUnit)
    }
}
