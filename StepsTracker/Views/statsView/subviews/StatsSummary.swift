import SwiftUI

struct StatsDashboard: View {
    let dailySteps: [DailyStep]
    let weeklySummaries: [WeeklyStepSummary]
    let goal: Int
    let weekStart: Date
    let isLoading: Bool
    let canNavigateForward: Bool
    let onPreviousWeek: () -> Void
    let onNextWeek: () -> Void
    let onCurrentWeek: () -> Void
    @State private var selectedDate: Date?
    @State private var selectedAverageWeek: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectedEntry: DailyStep? {
        ChartSelectionResolver.dailyEntry(for: selectedDate, in: dailySteps)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                WeekNavigator(
                    weekStart: weekStart,
                    isLoading: isLoading,
                    canNavigateForward: canNavigateForward,
                    onPreviousWeek: onPreviousWeek,
                    onNextWeek: onNextWeek,
                    onCurrentWeek: onCurrentWeek
                )

                ActivityColumns {
                    ChartSection(title: "Daily steps") {
                        VStack(alignment: .leading, spacing: 14) {
                            InteractiveChart(
                                dailySteps: dailySteps,
                                goal: goal,
                                weekStart: weekStart,
                                selectedDate: $selectedDate
                            )

                            DaySelector(
                                dailySteps: dailySteps,
                                selectedDate: $selectedDate
                            )

                            Group {
                                if let selectedEntry {
                                    SelectionCard(
                                        entry: selectedEntry,
                                        goal: goal,
                                        onClear: { selectedDate = nil }
                                    )
                                    .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                                }
                            }
                            .animation(reduceMotion ? nil : .snappy, value: selectedEntry?.id)
                        }
                    }

                    VStack(spacing: 16) {
                        StatsSummary(dailySteps: dailySteps)
                        ChartSection(title: "Daily average by week") {
                            WeeklyAverageChart(
                                summaries: weeklySummaries,
                                selectedWeekStart: $selectedAverageWeek
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: 1100)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .onChange(of: weekStart) { _, _ in
            selectedDate = nil
            selectedAverageWeek = nil
        }
    }
}

private struct WeekNavigator: View {
    let weekStart: Date
    let isLoading: Bool
    let canNavigateForward: Bool
    let onPreviousWeek: () -> Void
    let onNextWeek: () -> Void
    let onCurrentWeek: () -> Void

    private var weekEnd: Date {
        Calendar.autoupdatingCurrent.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onPreviousWeek) {
                Label("Previous week", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .disabled(isLoading)

            VStack(spacing: 0) {
                Text((weekStart..<weekEnd).formatted(.interval.day().month(.abbreviated).year()))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                if isLoading {
                    ProgressView().controlSize(.small)
                } else if canNavigateForward {
                    Button("This week", action: onCurrentWeek)
                        .font(.subheadline.bold())
                        .frame(minHeight: 44)
                } else {
                    Text("This week").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            Button(action: onNextWeek) {
                Label("Next week", systemImage: "chevron.forward")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
            .disabled(isLoading || !canNavigateForward)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .modifier(NavigatorStyle())
    }
}

private struct NavigatorStyle: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: .rect(cornerRadius: 28))
        } else {
            content.background(.regularMaterial, in: .rect(cornerRadius: 28))
        }
    }
}

private struct ChartSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.title3, design: .rounded, weight: .bold))
            content
        }
        .activityPanel()
    }
}

struct StatsSummary: View {
    let dailySteps: [DailyStep]

    private var totalSteps: Int {
        StatsCalculator.totalWeeklySteps(dailySteps: dailySteps)
    }

    private var averageSteps: Int {
        StatsCalculator.averageDailySteps(dailySteps: dailySteps)
    }

    private var bestDaySteps: Int {
        StatsCalculator.bestDaySteps(dailySteps: dailySteps)
    }

    var body: some View {
        VStack(spacing: 12) {
            StatisticCard(title: "Daily average", value: averageSteps, icon: "figure.walk")
            Divider()
            StatisticCard(title: "Weekly total", value: totalSteps, icon: "sum")
            Divider()
            StatisticCard(title: "Best day", value: bestDaySteps, icon: "star.fill")
        }
        .activityPanel()
    }
}

private struct DaySelector: View {
    @Environment(\.appTheme) private var theme
    let dailySteps: [DailyStep]
    @Binding var selectedDate: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var selectedEntry: DailyStep? {
        ChartSelectionResolver.dailyEntry(for: selectedDate, in: dailySteps)
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(dailySteps) { entry in
                    dayButton(for: entry)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .accessibilityLabel("Selected day")
    }

    private func dayButton(for entry: DailyStep) -> some View {
        let isSelected = selectedEntry?.id == entry.id

        return Button {
            withAnimation(reduceMotion ? nil : .snappy) {
                selectedDate = isSelected ? nil : entry.date
            }
        } label: {
            VStack(spacing: 3) {
                Text(entry.date, format: .dateTime.weekday(.narrow))
                    .font(.caption.weight(.semibold))

                Text(entry.date, format: .dateTime.day())
                    .font(.headline)
                    .monospacedDigit()

                Text(entry.steps, format: .number.notation(.compactName))
                    .font(.caption2)
                    .foregroundStyle(isSelected ? theme.accent : .secondary)
                    .monospacedDigit()
            }
            .foregroundStyle(isSelected ? theme.accent : .primary)
            .frame(minWidth: 50, minHeight: 54)
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .background(
                isSelected ? theme.accent.opacity(0.12) : Color.secondary.opacity(0.07),
                in: .rect(cornerRadius: 12)
            )
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(theme.accent, lineWidth: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(entry.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(String(localized: "\(entry.steps) steps"))
        .accessibilityHint(isSelected ? "Tap the same day to deselect" : "Select day")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct StatisticCard: View {
    let title: LocalizedStringKey
    let value: Int
    let icon: String
    @Environment(\.appTheme) private var theme

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(theme.accent)

            LabeledContent {
                Text(value, format: .number)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            } label: {
                Text(title).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
