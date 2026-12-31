import Foundation

struct WidgetWeek: Sendable {
    static let group = "group.josemalagon.es.StepsTracker"
    let totals: [Int]
    let goal: Int
    var today: Int? { totals.last }
    var remaining: Int { max(0, goal - (today ?? 0)) }
    var progress: Double { min(1, Double(today ?? 0) / Double(max(1, goal))) }
    var average: Int { totals.reduce(0, +) / max(1, totals.count) }
}
