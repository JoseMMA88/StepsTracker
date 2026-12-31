import SwiftUI

struct StatsView: View {
    @Environment(StepModel.self) private var stepModel

    var body: some View {
        NavigationStack {
            content
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Statistics")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        if stepModel.dataState == .ready {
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
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch stepModel.dataState {
        case .loading:
            ProgressView("Loading statistics")
        case .needsHealthPermission:
            ContentUnavailableView {
                Label("Allow access to see your week", systemImage: "heart.text.square")
            } description: {
                Text("Health access is needed to show your activity history.")
            } actions: {
                Button("Allow Health access") {
                    Task { await stepModel.requestHealthPermission() }
                }
                .buttonStyle(.borderedProminent)
            }
        case .unavailable:
            ContentUnavailableView(
                "Statistics unavailable",
                systemImage: "chart.bar.xaxis",
                description: Text("This device cannot provide step data.")
            )
        case .failed(let message):
            ContentUnavailableView {
                Label("Unable to load statistics", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try again") {
                    Task { await stepModel.refresh() }
                }
                .buttonStyle(.borderedProminent)
            }
        case .ready:
            StatisticsHistoryView(stepModel: stepModel)
        }
    }
}

private struct StatisticsHistoryView: View {
    let stepModel: StepModel

    @State private var previousWeek: Date?
    @State private var history: StepStatisticsHistory?
    @State private var errorMessage: String?
    @State private var isLoading = true
    @State private var retry = 0

    private struct HistoryRequest: Equatable {
        let week: Date
        let refreshing: Bool
        let retry: Int
        let recentDays: [DailyStep]
    }

    private var selectedWeek: Date { previousWeek ?? currentWeekStart }

    private var calendar: Calendar { .autoupdatingCurrent }

    private var currentWeekStart: Date {
        calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
    }

    var body: some View {
        Group {
            if let history {
                StatsDashboard(
                    dailySteps: history.dailySteps,
                    weeklySummaries: history.weeklySummaries,
                    goal: stepModel.goalSteps,
                    weekStart: history.selectedWeekStart,
                    isLoading: isLoading || stepModel.isUpdating,
                    canNavigateForward: selectedWeek < currentWeekStart,
                    onPreviousWeek: showPreviousWeek,
                    onNextWeek: showNextWeek,
                    onCurrentWeek: showCurrentWeek
                )
            } else if let errorMessage {
                ContentUnavailableView {
                    Label("Unable to load statistics", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Try again") {
                        retry += 1
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView("Loading statistics")
            }
        }
        .task(id: HistoryRequest(
            week: selectedWeek,
            refreshing: stepModel.isRefreshing,
            retry: retry,
            recentDays: stepModel.dailySteps
        )) {
            guard !stepModel.isRefreshing else { return }
            await loadHistory()
        }
        .alert("Unable to load statistics", isPresented: Binding(
            get: { history != nil && errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("Try again") { retry += 1 }
            Button("Done", role: .cancel) {
                previousWeek = history?.selectedWeekStart
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func loadHistory() async {
        let requestedWeek = selectedWeek
        isLoading = true
        errorMessage = nil

        do {
            let loadedHistory = try await stepModel.statisticsHistory(forWeekContaining: requestedWeek)
            guard !Task.isCancelled, selectedWeek == requestedWeek else { return }
            history = loadedHistory
            isLoading = false
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, selectedWeek == requestedWeek else { return }
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }

    private func showPreviousWeek() {
        previousWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: selectedWeek)
    }

    private func showNextWeek() {
        guard selectedWeek < currentWeekStart,
              let nextWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: selectedWeek) else { return }
        previousWeek = nextWeek < currentWeekStart ? nextWeek : nil
    }

    private func showCurrentWeek() {
        previousWeek = nil
    }
}
