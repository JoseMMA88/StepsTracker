import XCTest
@testable import StepsTracker

final class WidgetTests: XCTestCase {
    func testProgressAndAverageUseAllSevenDays() {
        let week = WidgetWeek(totals: [1000, 0, 0, 0, 0, 0, 6000], goal: 5000)
        XCTAssertEqual(week.progress, 1)
        XCTAssertEqual(week.average, 1000)
        XCTAssertEqual(week.remaining, 0)
    }

    func testMissingDataIsNotAZeroStepDay() {
        XCTAssertNil(WidgetWeek(totals: [], goal: 0).today)
        XCTAssertEqual(WidgetWeek(totals: [0], goal: 5000).today, 0)
    }
}
