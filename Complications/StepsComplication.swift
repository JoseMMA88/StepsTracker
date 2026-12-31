import SwiftUI
import WidgetKit

private struct StepsEntry: TimelineEntry {
    let date: Date
    let steps: Int?
    let goal: Int
    var progress: Double { WatchGoal.progress(steps: steps ?? 0, goal: goal) }
}

private struct StepsTimeline: TimelineProvider {
    func placeholder(in context: Context) -> StepsEntry {
        StepsEntry(date: .now, steps: 7_500, goal: WatchGoal.fallback)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (StepsEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)) }
        else { getTimeline(in: context) { completion($0.entries[0]) } }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<StepsEntry>) -> Void) {
        let now = Date.now
        let nextUpdate = now.addingTimeInterval(30 * 60)
        let midnight = Calendar.current.dateInterval(of: .day, for: now)?.end ?? nextUpdate
        let goal = WatchGoal.current
        Task {
            let summary = try? await WatchSteps.week(at: now)
            let current = StepsEntry(date: now, steps: summary?.today, goal: goal)
            let rollover = StepsEntry(date: midnight, steps: nil, goal: goal)
            completion(Timeline(entries: [current, rollover], policy: .after(min(nextUpdate, midnight))))
        }
    }
}

private struct StepsAccessory: View {
    @Environment(\.widgetFamily) private var family
    let entry: StepsEntry
    private var amount: String { entry.steps?.formatted() ?? "–" }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Label("\(amount) steps", systemImage: "figure.walk")
            case .accessoryCorner:
                Text(amount)
                    .widgetCurvesContent()
                    .widgetLabel { ProgressView(value: entry.progress) }
            case .accessoryCircular:
                Gauge(value: entry.progress) {
                    Image(systemName: "figure.walk")
                } currentValueLabel: {
                    Text(amount).minimumScaleFactor(0.45)
                }
                .gaugeStyle(.accessoryCircular)
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Label("Today", systemImage: "figure.walk")
                        .font(.caption.bold()).widgetAccentable()
                    Text("\(amount) / \(entry.goal.formatted())")
                        .font(.headline).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                    ProgressView(value: entry.progress)
                }
            }
        }
        .tint(.mint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today")
        .accessibilityValue("\(amount) steps of \(entry.goal.formatted())")
        .privacySensitive()
        .containerBackground(for: .widget) { Color.black }
    }
}

@main
struct StepsComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StepsComplication", provider: StepsTimeline()) { entry in
            StepsAccessory(entry: entry)
        }
        .configurationDisplayName("Today's steps")
        .description("See your steps and daily goal on your watch face.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}
