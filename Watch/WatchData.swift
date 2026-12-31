import Foundation

enum WatchGoal {
    static var store: UserDefaults? { UserDefaults(suiteName: "group.josemalagon.es.StepsTracker") }
    static let key = "goalSteps"
    static let fallback = 10_000

    static var current: Int {
        guard let goal = store?.integer(forKey: key), (1...100_000).contains(goal) else { return fallback }
        return goal
    }

    static func progress(steps: Int, goal: Int) -> Double {
        guard goal > 0 else { return 0 }
        return min(1, max(0, Double(steps) / Double(goal)))
    }
}

struct WatchSummary: Sendable {
    let days: [DailyStep]
    var today: Int { days.last?.steps ?? 0 }
    var dailyAverage: Int { days.reduce(0) { $0 + $1.steps } / max(days.count, 1) }

    init(range: Range<Date>, totals: [Date: Int], calendar: Calendar) {
        days = (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: range.lowerBound) else { return nil }
            let day = calendar.startOfDay(for: date)
            return DailyStep(date: day, steps: totals[day] ?? 0, calendar: calendar)
        }
    }

    static func range(endingOn date: Date, calendar: Calendar) throws -> Range<Date> {
        guard let today = calendar.dateInterval(of: .day, for: date),
              let first = calendar.date(byAdding: .day, value: -6, to: today.start) else {
            throw StepDataProviderError.invalidDateRange
        }
        return calendar.startOfDay(for: first)..<today.end
    }
}

#if os(watchOS)
@MainActor
enum WatchSteps {
    static let provider: any StepDataProviding = {
        #if DEBUG && targetEnvironment(simulator)
        DemoStepDataProvider()
        #else
        HealthKitStepDataProvider()
        #endif
    }()

    static func week(at date: Date) async throws -> WatchSummary? {
        let calendar = Calendar.current
        let range = try WatchSummary.range(endingOn: date, calendar: calendar)
        let totals = try await provider.steps(in: range)
        try Task.checkCancellation()
        guard !totals.isEmpty else { return nil }
        return WatchSummary(range: range, totals: totals, calendar: calendar)
    }
}
#endif
