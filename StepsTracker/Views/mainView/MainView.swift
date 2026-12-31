import SwiftUI

struct MainView: View {
    @Environment(StepModel.self) private var stepModel

    var body: some View {
        NavigationStack {
            dashboard
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Today")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        if stepModel.dataState == .ready {
                            refreshButton
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private var dashboard: some View {
        switch stepModel.dataState {
        case .loading:
            DashboardLoadingView()
        case .needsHealthPermission:
            PermissionRequiredView {
                await stepModel.requestHealthPermission()
            }
        case .unavailable:
            ContentUnavailableView(
                "Step tracking is unavailable",
                systemImage: "figure.walk",
                description: Text("This device cannot provide step data.")
            )
        case .failed(let message):
            DashboardErrorView(message: message) {
                await stepModel.refresh()
            }
        case .ready:
            ScrollView {
                ActivityColumns {
                    DailyGoalView(
                        steps: stepModel.todaySteps,
                        goal: stepModel.goalSteps,
                        progress: stepModel.progress()
                    )
                    RecentActivity(days: stepModel.dailySteps, goal: stepModel.goalSteps)
                }
                .frame(maxWidth: 1050)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .refreshable { await stepModel.refresh() }
        }
    }

    private var refreshButton: some View {
        Button {
            Task { await stepModel.refresh() }
        } label: {
            if stepModel.isUpdating {
                ProgressView()
            } else {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
        }
        .disabled(stepModel.isUpdating)
        .accessibilityLabel("Refresh steps")
    }
}

private struct RecentActivity: View {
    let days: [DailyStep]
    let goal: Int
    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Last seven days", systemImage: "calendar")
                .font(.headline)
                .foregroundStyle(theme.accent)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(days) { day in
                    dayBar(day)
                }
            }
            .accessibilityElement(children: .contain)

            Divider()
            LabeledContent("Daily average") {
                Text(StatsCalculator.averageDailySteps(dailySteps: days), format: .number)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
            }
            if days.last?.steps == 0 {
                Text("If steps are missing, check your data and permissions in Health.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .activityPanel()
    }

    private func dayBar(_ day: DailyStep) -> some View {
        let fraction = min(Double(day.steps) / Double(max(goal, 1)), 1)
        let isToday = day.date == days.last?.date
        return VStack(spacing: 8) {
            Capsule()
                .fill(theme.accent.opacity(0.10))
                .frame(width: 14, height: 74)
                .overlay(alignment: .bottom) {
                    Capsule()
                        .fill(isToday ? theme.accent : theme.companion)
                        .frame(height: 74 * fraction)
                }
            Text(day.date, format: .dateTime.weekday(.narrow))
                .font(.caption.bold())
                .foregroundStyle(isToday ? theme.accent : .secondary)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).day().month()))
        .accessibilityValue(String(localized: "\(day.steps) steps"))
    }
}

private struct DashboardLoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Loading your steps")
                .font(.headline)
            Text("This can take a moment.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct PermissionRequiredView: View {
    let requestPermission: () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Allow access to your steps", systemImage: "heart.text.square")
        } description: {
            Text("Allow Steps On Track to read your steps and walking and running distance from Apple Health. You can change access in Health at any time.")
        } actions: {
            Button("Allow Health access") {
                Task {
                    await requestPermission()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

private struct DashboardErrorView: View {
    let message: String
    let retry: () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Unable to load steps", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Try again") {
                Task {
                    await retry()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}
