import SomaFuseWatchSync
import SwiftUI
import WidgetKit

struct DaysSinceEntry: TimelineEntry {
    let date: Date
    let lastWeighIn: Date?

    var days: Int? {
        lastWeighIn.map { LastWeighIn.days(since: $0, now: date) }
    }
}

struct DaysSinceProvider: TimelineProvider {
    func placeholder(in context: Context) -> DaysSinceEntry {
        DaysSinceEntry(date: .now, lastWeighIn: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (DaysSinceEntry) -> Void) {
        completion(DaysSinceEntry(date: .now, lastWeighIn: LastWeighIn.date(in: LastWeighIn.sharedDefaults)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaysSinceEntry>) -> Void) {
        let now = Date.now
        let lastWeighIn = LastWeighIn.date(in: LastWeighIn.sharedDefaults)
        let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0), matchingPolicy: .nextTime) ?? now.addingTimeInterval(86_400)
        let entries = [now, midnight].map { DaysSinceEntry(date: $0, lastWeighIn: lastWeighIn) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct DaysSinceView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DaysSinceEntry

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "scalemass.fill")
                        .font(.caption2)
                    if let days = entry.days {
                        Text(days, format: .number)
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .minimumScaleFactor(0.5)
                    } else {
                        Text(verbatim: "–")
                            .font(.title3)
                    }
                }
            }
        case .accessoryInline:
            Label { label } icon: { Image(systemName: "scalemass.fill") }
        default:
            VStack(alignment: .leading) {
                Label("SomaFuse", systemImage: "scalemass.fill")
                    .font(.headline)
                    .widgetAccentable()
                label
                    .font(.body)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var label: Text {
        if let days = entry.days {
            Text("\(days) days since last weigh-in")
        } else {
            Text("No shared weigh-ins")
        }
    }
}

struct DaysSinceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DaysSince", provider: DaysSinceProvider()) { entry in
            DaysSinceView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Days since last weigh-in")
        .description("Shows how many days have passed since your last weigh-in, without any weight.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct SomaFuseWatchWidgets: WidgetBundle {
    var body: some Widget {
        DaysSinceWidget()
    }
}
