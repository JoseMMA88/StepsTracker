import SwiftUI

struct InsightsView: View {
    let goal: Int
    @Environment(StepModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var snapshot: ProgressSnapshot?
    @State private var failed = false
    @State private var generation = 0

    var body: some View {
        NavigationStack {
            content
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Progress")
        }
    }

    @ViewBuilder private var content: some View {
        switch model.dataState {
        case .loading:
            ProgressView("Loading statistics")
        case .needsHealthPermission:
            ContentUnavailableView {
                Label("Allow access to your steps", systemImage: "heart.text.square")
            } actions: {
                permissionButton
            }
        case .failed, .unavailable:
            ContentUnavailableView {
                Label("Statistics unavailable", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Try again") { Task { await model.refresh() } }
            }
        case .ready:
            ZStack { dashboard }
                .task(id: scenePhase == .active ? goal : nil) {
                    if scenePhase == .active { await reload() }
                }
                .refreshable { await reload() }
        }
    }

    @ViewBuilder private var dashboard: some View {
        if let snapshot {
            ScrollView {
                ActivityColumns {
                    VStack(spacing: 16) {
                        PeriodComparison(report: snapshot.report)
                        distance(snapshot)
                    }
                    VStack(spacing: 16) {
                        PersonalRecords(report: snapshot.report, goal: goal)
                        Achievements(earned: snapshot.report.achievements)
                    }
                }
                .frame(maxWidth: 1050)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .privacySensitive()
        } else if failed {
            ContentUnavailableView {
                Label("Unable to load statistics", systemImage: "exclamationmark.triangle")
            } actions: {
                Button("Try again") { Task { await reload() } }
            }
        } else {
            ProgressView("Loading statistics")
        }
    }

    private func distance(_ snapshot: ProgressSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(copy("Distance today", "Distancia de hoy"), systemImage: "figure.walk.motion")
                .font(.headline)
                .foregroundStyle(theme.accent)
            if let meters = snapshot.metersToday {
                let unit: UnitLength = locale.measurementSystem == .us ? .miles : .kilometers
                let distance = Measurement(value: meters, unit: UnitLength.meters).converted(to: unit)
                Text(distance, format: .measurement(width: .abbreviated, usage: .asProvided,
                                                    numberFormatStyle: .number.precision(.fractionLength(2))))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                Text(copy("Walking and running", "Caminando y corriendo"))
                    .foregroundStyle(.secondary)
            } else if snapshot.canRequestDistance {
                Text(copy("Connect Health to see your walking and running distance.",
                          "Conecta Salud para ver la distancia que caminas y corres."))
                permissionButton
            } else {
                Text(copy("No distance available. Check your data and permissions in Health.",
                          "Sin distancia disponible. Revisa tus datos y permisos en Salud."))
                    .foregroundStyle(.secondary)
            }
        }
        .activityPanel()
    }

    private var permissionButton: some View {
        Button("Allow Health access") { Task { await model.requestHealthPermission() } }
            .buttonStyle(.borderedProminent)
    }

    private func reload() async {
        generation += 1
        let request = generation
        failed = false
        do {
            let result = try await InsightsLoader.load(goal: goal, demo: model.isUsingDemoData) { range in
                try await model.stepTotals(in: range)
            }
            guard !Task.isCancelled, request == generation else { return }
            snapshot = result
        } catch {
            guard !Task.isCancelled, request == generation else { return }
            snapshot = nil
            failed = true
        }
    }
}

private struct PeriodComparison: View {
    let report: ActivityInsights
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var annual = false

    private var comparison: ActivityInsights.Comparison { annual ? report.year : report.month }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker(copy("Compare steps", "Comparar pasos"), selection: $annual) {
                Text(copy("Month", "Mes")).tag(false)
                Text(copy("Year", "Año")).tag(true)
            }
            .pickerStyle(.segmented)
            VStack(alignment: .leading, spacing: 4) {
                Text(copy("Steps per day", "Pasos al día")).foregroundStyle(.secondary)
                Text(comparison.current.average, format: .number)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            Divider()
            Text(copy("Total steps", "Pasos totales")).font(.headline)
            bar(comparison.current, color: theme.accent)
            bar(comparison.previous, color: theme.companion)
            if let change = comparison.change {
                let percentage = change.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
                let baseline = annual ? copy("vs. last year", "respecto al año pasado")
                                      : copy("vs. last month", "respecto al mes pasado")
                Text(verbatim: "\(percentage) \(baseline)")
                    .font(.subheadline.bold())
                    .foregroundStyle(theme.accent)
            }
        }
        .animation(reduceMotion ? nil : .smooth, value: annual)
        .activityPanel()
    }

    private func bar(_ period: ActivityInsights.Period, color: Color) -> some View {
        let maximum = max(comparison.current.steps, comparison.previous.steps, 1)
        let range = period.start..<period.lastDay
        let label = range.isEmpty ? period.start.formatted(date: .abbreviated, time: .omitted)
                                  : range.formatted(.interval.day().month(.abbreviated).year())
        return VStack(alignment: .leading, spacing: 6) {
            LabeledContent(label) {
                Text(period.steps, format: .number).bold().foregroundStyle(.primary)
            }
            .font(.subheadline)
            ProgressView(value: Double(period.steps), total: Double(maximum))
                .tint(color)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PersonalRecords: View {
    let report: ActivityInsights
    let goal: Int
    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(copy("Personal records", "Récords personales"), systemImage: "trophy.fill")
                .font(.headline).foregroundStyle(theme.accent)
            if let date = report.bestDay {
                Text(String(localized: "\(report.bestSteps) steps"))
                    .font(.system(.title, design: .rounded, weight: .bold))
                Text(date, format: .dateTime.day().month(.wide).year())
                    .foregroundStyle(.secondary)
                Divider()
                LabeledContent(copy("Current streak", "Racha actual"), value: dayCount(report.currentStreak))
                LabeledContent(copy("Best streak", "Mejor racha"), value: dayCount(report.longestStreak))
                LabeledContent(copy("Goals reached", "Metas alcanzadas"), value: report.goalsMet.formatted())
                Text(copy("Based on your current goal of \(goal.formatted()) steps.",
                          "Según tu meta actual de \(goal.formatted()) pasos."))
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("If steps are missing, check your data and permissions in Health.")
            }
        }
        .activityPanel()
    }

    private func dayCount(_ days: Int) -> String {
        if days == 1 { return copy("1 day", "1 día") }
        return copy("\(days.formatted()) days", "\(days.formatted()) días")
    }
}

private struct Achievements: View {
    let earned: Set<ActivityInsights.Achievement>
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric private var badgeWidth: CGFloat = 116

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            LabeledContent {
                Text("\(earned.count)/\(ActivityInsights.Achievement.allCases.count)")
            } label: {
                Label(copy("Achievements", "Logros"), systemImage: "medal.fill")
                    .foregroundStyle(theme.accent)
            }
            .font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: min(185, badgeWidth)))], spacing: 16) {
                ForEach(ActivityInsights.Achievement.allCases, id: \.self) { badge in
                    badgeView(badge, unlocked: earned.contains(badge))
                }
            }
        }
        .activityPanel()
    }

    private func badgeView(_ badge: ActivityInsights.Achievement, unlocked: Bool) -> some View {
        VStack(spacing: 8) {
            Image(systemName: badge.symbol)
                .font(.title)
                .foregroundStyle(unlocked ? theme.accent : .secondary)
                .symbolEffect(.bounce, value: unlocked && !reduceMotion)
                .frame(minWidth: 64, minHeight: 64)
                .background(unlocked ? theme.glow.opacity(0.18) : Color.secondary.opacity(0.09), in: .circle)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: unlocked ? "checkmark.circle.fill" : "lock.circle.fill")
                        .foregroundStyle(unlocked ? theme.accent : .secondary)
                        .background(.background, in: .circle)
                }
            Text(badge.name).font(.subheadline.bold()).multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(badge.name)
        .accessibilityValue(unlocked ? copy("Unlocked", "Conseguido") : copy("Locked", "Pendiente"))
    }
}

private extension ActivityInsights.Achievement {
    var symbol: String {
        switch self {
        case .firstGoal: "target"
        case .week: "flame.fill"
        case .twentyThousandSteps: "shoeprints.fill"
        case .hundredGoals: "crown.fill"
        }
    }

    var name: String {
        switch self {
        case .firstGoal: copy("First goal", "Primera meta")
        case .week: copy("7 in a row", "7 días seguidos")
        case .twentyThousandSteps: copy("20,000 in a day", "20.000 en un día")
        case .hundredGoals: copy("100 goals", "100 metas")
        }
    }
}

private func copy(_ english: String, _ spanish: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true ? spanish : english
}
