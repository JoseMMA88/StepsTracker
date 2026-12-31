import SwiftUI
import WidgetKit

private struct Entry: TimelineEntry {
    let date: Date
    let week: WidgetWeek
    let theme: AppTheme
    static let preview = Entry(date: .now, week: .init(totals: [5100, 7700, 10140, 4810, 6490, 9020, 8450], goal: 10000), theme: .mint)
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { .preview }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (Entry) -> Void) {
        if context.isPreview { completion(.preview); return }
        Task { completion(await current()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<Entry>) -> Void) {
        Task {
            let item = await current()
            let midnight = Calendar.current.dateInterval(of: .day, for: item.date)?.end
            var entries = [item]
            let refresh = item.date.addingTimeInterval(1800)
            if let midnight, midnight <= refresh {
                entries.append(Entry(date: midnight, week: .init(totals: [], goal: item.week.goal), theme: item.theme))
            }
            completion(Timeline(entries: entries, policy: .after(min(refresh, midnight ?? refresh))))
        }
    }

    @MainActor private func current() async -> Entry {
        let prefs = UserDefaults(suiteName: WidgetWeek.group)
        let goal = prefs?.object(forKey: "goalSteps") as? Int ?? 10000
        let theme = AppTheme(rawValue: prefs?.string(forKey: "appTheme") ?? "") ?? .mint
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let dates = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        #if DEBUG && targetEnvironment(simulator)
        let provider = DemoStepDataProvider()
        #else
        let provider = HealthKitStepDataProvider()
        #endif
        var totals: [Int] = []
        if let start = dates.first, let values = try? await provider.steps(in: start..<now), !values.isEmpty {
            totals = dates.map { values[$0] ?? 0 }
        }
        return Entry(date: now, week: WidgetWeek(totals: totals, goal: goal), theme: theme)
    }
}

private struct WidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    private var week: WidgetWeek { entry.week }
    private var es: Bool { Locale.current.language.languageCode?.identifier == "es" }

    var body: some View {
        Group {
            if let today = week.today {
                switch family {
                case .accessoryInline:
                    Label("\(today.formatted()) \(es ? "pasos" : "steps")", systemImage: "figure.walk")
                case .accessoryCircular:
                    Gauge(value: week.progress) {
                        Image(systemName: "figure.walk")
                    } currentValueLabel: {
                        Text(today, format: .number.notation(.compactName))
                    }.gaugeStyle(.accessoryCircular)
                case .accessoryRectangular:
                    VStack(alignment: .leading) {
                        Label("\(today.formatted()) / \(week.goal.formatted())", systemImage: "figure.walk")
                        ProgressView(value: week.progress)
                    }
                default: dashboard(today)
                }
            } else {
                Label(es ? "Abrir app" : "Open app", systemImage: "figure.walk")
            }
        }
        .privacySensitive()
        .containerBackground(.background, for: .widget)
    }

    private func dashboard(_ today: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        ZStack {
                            Circle().stroke(entry.theme.accent.opacity(0.16), lineWidth: 5)
                            Circle().trim(from: 0, to: week.progress)
                                .stroke(entry.theme.accent, style: .init(lineWidth: 5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Image(systemName: "figure.walk").font(.headline)
                        }.frame(width: 36, height: 36).widgetAccentable()
                        Text(week.progress, format: .percent).font(.headline)
                    }.foregroundStyle(entry.theme.accent)
                    Text(today, format: .number).font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(es ? "Meta: \(week.goal.formatted())" : "Goal: \(week.goal.formatted())")
                        .foregroundStyle(.secondary).font(.caption)
                }
                if family == .systemMedium { bars }
            }
            if family == .systemLarge {
                Text(es ? "Últimos 7 días" : "Last 7 days").font(.headline)
                bars
                HStack {
                    Text(es ? "Media diaria" : "Daily average")
                    Spacer()
                    Text(week.average, format: .number).bold()
                }
                Text(es ? "Te faltan \(week.remaining.formatted()) pasos" : "\(week.remaining.formatted()) steps left")
                    .foregroundStyle(.secondary)
            }
        }.lineLimit(1).minimumScaleFactor(0.65)
    }

    private var bars: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(week.totals.indices, id: \.self) { i in
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        Capsule().fill(i == 6 ? entry.theme.accent : entry.theme.companion.opacity(0.75))
                            .frame(height: max(3, geo.size.height * CGFloat(week.totals[i]) / CGFloat(max(1, week.totals.max() ?? 1))))
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                    if let day = Calendar.current.date(byAdding: .day, value: i - 6, to: entry.date) {
                        Text(day, format: .dateTime.weekday(.narrow)).font(.caption2)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(week.totals[i], format: .number))
            }
        }
    }
}

@main
struct StepsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StepsWidget", provider: Provider()) { WidgetView(entry: $0) }
            .configurationDisplayName("Steps On Track")
            .description(Locale.current.language.languageCode?.identifier == "es" ? "Tu meta y los últimos siete días." : "Your goal and the last seven days.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryInline, .accessoryRectangular])
    }
}
