// Standalone check: swiftc Watch/WatchData.swift StepsTracker/Model/StepDataProvider.swift Watch/Tests/WatchSummaryTests.swift -o /tmp/watch-test
import Foundation

@main
struct WatchSummaryTests {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        for month in [3, 10] {
            let date = calendar.date(from: DateComponents(year: 2026, month: month, day: 31, hour: 18))!
            let range = try WatchSummary.range(endingOn: date, calendar: calendar)
            let today = calendar.startOfDay(for: date)
            let week = WatchSummary(range: range, totals: [range.lowerBound: 5_000, today: 9_000], calendar: calendar)
            precondition(week.days.count == 7)
            precondition(week.days.last?.date == today)
            precondition(week.today == 9_000)
            precondition(week.dailyAverage == 2_000)
            precondition(week.days[1].steps == 0)
            precondition(week.days.allSatisfy { $0.date == calendar.startOfDay(for: $0.date) })
            precondition(WatchGoal.progress(steps: week.today, goal: 5_000) == 1)
            precondition(WatchGoal.progress(steps: week.today, goal: 10_000) == 0.9)
            precondition(WatchGoal.progress(steps: week.today, goal: 0) == 0)
        }
    }
}
