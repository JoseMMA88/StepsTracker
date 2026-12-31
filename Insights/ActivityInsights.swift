import Foundation

struct ActivityInsights: Sendable {
    enum Achievement: CaseIterable {
        case firstGoal, week, twentyThousandSteps, hundredGoals
    }

    enum CalculationError: Error { case invalidDate }

    let month: Comparison
    let year: Comparison
    private(set) var currentStreak = 0
    private(set) var longestStreak = 0
    private(set) var bestDay: Date?
    private(set) var bestSteps = 0
    private(set) var goalsMet = 0

    var achievements: Set<Achievement> {
        var earned: Set<Achievement> = []
        if goalsMet > 0 { earned.insert(.firstGoal) }
        if longestStreak >= 7 { earned.insert(.week) }
        if bestSteps >= 20_000 { earned.insert(.twentyThousandSteps) }
        if goalsMet >= 100 { earned.insert(.hundredGoals) }
        return earned
    }

    /// Keys are calendar day starts, as returned by the step provider. Missing days break a streak.
    init(steps: [Date: Int], goal: Int, now: Date, calendar: Calendar) throws {
        let today = calendar.startOfDay(for: now)
        month = try Comparison(.month, today: today, calendar: calendar, steps: steps)
        year = try Comparison(.year, today: today, calendar: calendar, steps: steps)

        var lastGoal: Date?
        var run = 0
        for date in steps.keys.sorted() where date <= today {
            let count = steps[date, default: 0]
            if count > bestSteps {
                bestSteps = count
                bestDay = date
            }
            guard count >= max(goal, 1) else { continue }
            goalsMet += 1
            let yesterday = calendar.date(byAdding: .day, value: -1, to: date)
            run = lastGoal == yesterday ? run + 1 : 1
            longestStreak = max(run, longestStreak)
            lastGoal = date
        }
        if let lastGoal, lastGoal == today || lastGoal == calendar.date(byAdding: .day, value: -1, to: today) {
            currentStreak = run
        }
    }

    struct Comparison: Sendable {
        let current: Period
        let previous: Period

        var change: Double? {
            guard previous.steps > 0 else { return nil }
            return Double(current.steps - previous.steps) / Double(previous.steps)
        }

        init(_ unit: Calendar.Component, today: Date, calendar: Calendar, steps: [Date: Int]) throws {
            guard let prior = calendar.date(byAdding: unit, value: -1, to: today) else {
                throw CalculationError.invalidDate
            }
            current = try Period(unit, through: today, calendar: calendar, steps: steps)
            previous = try Period(unit, through: prior, calendar: calendar, steps: steps)
        }
    }

    struct Period: Sendable {
        let start: Date
        let lastDay: Date
        let days: Int
        let steps: Int
        var average: Int { Int((Double(steps) / Double(days)).rounded()) }

        init(_ unit: Calendar.Component, through date: Date, calendar: Calendar, steps: [Date: Int]) throws {
            guard let first = calendar.dateInterval(of: unit, for: date)?.start,
                  let elapsed = calendar.dateComponents([.day], from: first, to: date).day else {
                throw CalculationError.invalidDate
            }
            start = first
            lastDay = date
            days = elapsed + 1
            self.steps = steps.reduce(into: 0) { total, entry in
                if (first...date).contains(entry.key) { total += max(entry.value, 0) }
            }
        }
    }
}
