import SwiftUI
import WidgetKit

@main
struct StepsWatchApp: App {
    init() { GoalSync.shared.activate() }

    var body: some Scene {
        WindowGroup { WatchDashboard() }
    }
}

private extension Color {
    static let stepMint = Color(red: 0.082, green: 0.839, blue: 0.627)
    static let stepIndigo = Color(red: 0.471, green: 0.4, blue: 1)
}

private struct WatchDashboard: View {
    @Environment(\.scenePhase) private var phase
    @AppStorage(WatchGoal.key, store: WatchGoal.store) private var goal = WatchGoal.fallback
    @State private var state: LoadState = .loading
    @State private var retry = 0
    #if DEBUG && targetEnvironment(simulator)
    @State private var page = ProcessInfo.processInfo.arguments.contains("-ShowWatchWeek") ? 1 : 0
    #else
    @State private var page = 0
    #endif

    enum LoadState {
        case loading, empty, failed, ready(WatchSummary)
    }

    var body: some View {
        Group {
            switch state {
            case .loading:
                ProgressView("Loading steps")
            case .empty:
                retryView("No steps available. Check access to steps in Health.")
            case .failed:
                retryView("Unable to load steps. Unlock your watch and try again.")
            case .ready(let summary):
                TabView(selection: $page) {
                    TodayRing(steps: summary.today, goal: goal)
                        .tag(0)
                    WeekChart(summary: summary, goal: goal)
                        .tag(1)
                }
                .tabViewStyle(.verticalPage)
                .privacySensitive()
            }
        }
        .task(id: phase == .active ? retry : nil) {
            guard phase == .active else { return }
            await load()
        }
    }

    private func retryView(_ message: LocalizedStringKey) -> some View {
        ScrollView {
            Text(message).multilineTextAlignment(.center).font(.footnote)
            Button("Retry", systemImage: "arrow.clockwise") {
                state = .loading
                retry += 1
            }
        }
    }

    private func load() async {
        do {
            try await WatchSteps.provider.requestAuthorization()
            while !Task.isCancelled {
                let summary = try await WatchSteps.week(at: .now)
                try Task.checkCancellation()
                let oldCount: Int? = if case let .ready(old) = state { old.today } else { nil }
                state = summary.map(LoadState.ready) ?? .empty
                if summary?.today != oldCount { WidgetCenter.shared.reloadAllTimelines() }
                try await Task.sleep(for: .seconds(60))
            }
        } catch {
            if !Task.isCancelled { state = .failed }
        }
    }
}

private struct TodayRing: View {
    let steps: Int
    let goal: Int
    private var progress: Double { WatchGoal.progress(steps: steps, goal: goal) }
    private let ringGradient = AngularGradient(colors: [.stepIndigo, .stepMint, .stepMint], center: .center)

    var body: some View {
        Circle()
            .stroke(Color.stepMint.opacity(0.17), lineWidth: 10)
            .overlay {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(ringGradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .overlay {
                VStack(spacing: 0) {
                    Label("Today", systemImage: steps >= goal ? "checkmark.circle.fill" : "figure.walk")
                        .font(.caption2.bold())
                        .foregroundStyle(Color.stepMint)
                    Text(steps.formatted())
                        .font(.title.bold())
                        .fontDesign(.rounded)
                    Text("Goal: \(goal.formatted())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.horizontal, 12)
                .padding(.vertical, 16)
            }
            .padding(9)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Today")
            .accessibilityValue("\(steps.formatted()) steps of \(goal.formatted())")
    }
}

private struct WeekChart: View {
    let summary: WatchSummary
    let goal: Int

    var body: some View {
        VStack(spacing: 3) {
            Text("Last 7 days")
                .font(.caption2.bold())
                .foregroundStyle(Color.stepMint)
            Text("Daily avg: \(summary.dailyAverage.formatted())")
                .font(.headline)
            let highest = summary.days.map(\.steps).max() ?? 0
            HStack(spacing: 4) {
                ForEach(summary.days) { day in
                    WeekBar(day: day, goal: goal, highest: highest)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
    }
}

private struct WeekBar: View {
    let day: DailyStep
    let goal: Int
    let highest: Int

    var body: some View {
        VStack(spacing: 2) {
            Capsule()
                .fill(.quaternary)
                .overlay(alignment: .bottom) {
                    Capsule()
                        .fill(day.steps >= goal ? Color.stepMint : Color.stepIndigo)
                        .scaleEffect(y: WatchGoal.progress(steps: day.steps, goal: highest), anchor: .bottom)
                }
            Text(day.date, format: .dateTime.weekday(.narrow))
                .font(.caption2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(day.date, format: .dateTime.weekday(.wide)))
        .accessibilityValue("\(day.steps.formatted()) steps")
    }
}
