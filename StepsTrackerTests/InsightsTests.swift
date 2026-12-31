import XCTest
@testable import StepsTracker

final class InsightsTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return calendar
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func insights(_ steps: [Date: Int], today: Date) throws -> ActivityInsights {
        try ActivityInsights(steps: steps, goal: 10_000, now: today, calendar: calendar)
    }

    func testUnfinishedTodayKeepsYesterdaysStreakEvenAcrossSpringClockChange() throws {
        let report = try insights([
            day(2026, 3, 28): 10_000,
            day(2026, 3, 29): 11_000,
            day(2026, 3, 30): 500
        ], today: day(2026, 3, 30))
        XCTAssertEqual(report.currentStreak, 2)
        XCTAssertEqual(report.longestStreak, 2)
        XCTAssertEqual(report.bestDay, day(2026, 3, 29))
        XCTAssertEqual(report.bestSteps, 11_000)
    }

    func testMissingDayBreaksRunAndFutureValuesAreIgnored() throws {
        let report = try insights([
            day(2026, 3, 26): 10_000,
            day(2026, 3, 27): 11_000,
            day(2026, 3, 29): 15_000,
            day(2026, 3, 31): 50_000
        ], today: day(2026, 3, 29))
        XCTAssertEqual(report.currentStreak, 1)
        XCTAssertEqual(report.longestStreak, 2)
        XCTAssertEqual(report.bestSteps, 15_000)
        XCTAssertEqual(report.goalsMet, 3)
        XCTAssertTrue(report.achievements.contains(.firstGoal))
        XCTAssertFalse(report.achievements.contains(.week))
    }

    func testAnOldRunDoesNotCountAsActive() throws {
        let steps = Dictionary(uniqueKeysWithValues: (1...7).map { (day(2026, 1, $0), 10_000) })
        let report = try insights(steps, today: day(2026, 1, 9))
        XCTAssertEqual(report.currentStreak, 0)
        XCTAssertEqual(report.longestStreak, 7)
        XCTAssertTrue(report.achievements.contains(.week))
    }

    func testComparisonsStopAtMatchingDateAndExcludeFollowingDay() throws {
        let report = try insights([
            day(2025, 1, 1): 2_000,
            day(2025, 3, 2): 8_000,
            day(2025, 3, 3): 12_000,
            day(2026, 2, 1): 9_000,
            day(2026, 2, 3): 4_000,
            day(2026, 3, 2): 11_000
        ], today: day(2026, 3, 2))
        XCTAssertEqual(report.month.previous.steps, 9_000)
        XCTAssertEqual(report.month.current.steps, 11_000)
        XCTAssertEqual(report.month.current.average, 5_500)
        XCTAssertEqual(report.year.previous.steps, 10_000)
        XCTAssertEqual(report.year.current.steps, 24_000)
        XCTAssertEqual(report.year.change, 1.4)
    }

    func testShorterPreviousMonthAndLeapYearDoNotSpillIntoMarch() throws {
        let report = try insights([day(2024, 2, 29): 300, day(2024, 3, 1): 400], today: day(2024, 3, 31))
        XCTAssertEqual(report.month.previous.steps, 300)
        XCTAssertEqual(report.month.previous.days, 29)
        let leap = try insights([day(2023, 3, 1): 500], today: day(2024, 2, 29))
        XCTAssertEqual(leap.year.previous.days, 59)
        XCTAssertEqual(leap.year.previous.steps, 0)
        XCTAssertNil(leap.year.change)
    }

    func testEmptyDataDoesNotAwardRecordsOrAchievements() throws {
        let report = try insights([:], today: day(2026, 1, 1))
        XCTAssertNil(report.bestDay)
        XCTAssertTrue(report.achievements.isEmpty)
        XCTAssertEqual(report.currentStreak, 0)
        XCTAssertNil(report.month.change)
    }

    func testAllAchievementsUnlockAtExactBoundariesAcrossYearEnd() throws {
        let today = day(2026, 1, 1)
        var steps = [Date: Int]()
        for offset in 0..<100 {
            let date = try XCTUnwrap(calendar.date(byAdding: .day, value: -offset, to: today))
            steps[date] = offset == 0 ? 20_000 : 10_000
        }
        let report = try insights(steps, today: today)
        XCTAssertEqual(report.achievements, Set(ActivityInsights.Achievement.allCases))
        XCTAssertEqual(report.currentStreak, 100)
        XCTAssertEqual(report.month.previous.steps, 10_000)
        XCTAssertEqual(report.year.current.steps, 20_000)
        XCTAssertEqual(report.bestDay, today)
    }

    func testAutumnClockChangeDoesNotSplitStreak() throws {
        let report = try insights([
            day(2026, 10, 25): 10_000,
            day(2026, 10, 26): 11_000
        ], today: day(2026, 10, 26))
        XCTAssertEqual(report.currentStreak, 2)
    }
}
