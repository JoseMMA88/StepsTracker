import SwiftUI
import WidgetKit

struct ContentView: View {
    @Environment(StepModel.self) private var model
    @Environment(\.scenePhase) private var phase
    @AppStorage("appTheme") private var theme: AppTheme = .mint
    @State private var selectedTab = AppTab.initial

    var body: some View {
        tabs
            .tint(theme.accent)
            .environment(\.appTheme, theme)
            .onChange(of: model.goalSteps, initial: true) { publishSettings() }
            .onChange(of: theme) { publishSettings() }
            .onChange(of: model.dailySteps) { WidgetCenter.shared.reloadAllTimelines() }
            .onChange(of: phase) {
                guard phase == .active else { return }
                GoalSync.shared.publish(model.goalSteps)
                refreshIfReady()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                refreshIfReady()
            }
    }

    private func refreshIfReady() {
        guard model.dataState == .ready, !model.isRefreshing else { return }
        Task { await model.refresh() }
    }

    private func publishSettings() {
        GoalSync.shared.publish(model.goalSteps)
        guard let shared = UserDefaults(suiteName: WidgetWeek.group) else { return }
        shared.set(model.goalSteps, forKey: "goalSteps")
        shared.set(theme.rawValue, forKey: "appTheme")
        WidgetCenter.shared.reloadAllTimelines()
    }

    @ViewBuilder private var tabs: some View {
        if #available(iOS 18, *) {
            TabView(selection: $selectedTab) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Tab(value: tab) { screen(tab) } label: { tab.label }
                }
            }
        } else {
            TabView(selection: $selectedTab) {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    screen(tab).tabItem { tab.label }.tag(tab)
                }
            }
        }
    }

    @ViewBuilder private func screen(_ tab: AppTab) -> some View {
        switch tab {
        case .today: MainView()
        case .statistics: StatsView()
        case .progress: InsightsView(goal: model.goalSteps)
        case .settings: SettingsView()
        }
    }
}

private enum AppTab: String, CaseIterable {
    case today, statistics, progress, settings

    static var initial: Self {
        #if DEBUG && targetEnvironment(simulator)
        if let tab = UserDefaults.standard.string(forKey: "initialTab") { return Self(rawValue: tab) ?? .today }
        #endif
        return .today
    }

    @ViewBuilder var label: some View {
        switch self {
        case .today: Label("Today", systemImage: "figure.walk")
        case .statistics: Label("Statistics", systemImage: "chart.bar")
        case .progress: Label("Progress", systemImage: "medal.fill")
        case .settings: Label("Settings", systemImage: "gear")
        }
    }
}
