import Foundation
import HealthKit

struct ProgressSnapshot: Sendable {
    let report: ActivityInsights
    let metersToday: Double?
    let canRequestDistance: Bool
}

enum InsightsLoader {
    static func load(
        goal: Int,
        demo: Bool,
        readSteps: @MainActor @Sendable (Range<Date>) async throws -> [Date: Int]
    ) async throws -> ProgressSnapshot {
        let calendar = Calendar.current
        let now = Date()
        guard let day = calendar.dateInterval(of: .day, for: now) else {
            throw ActivityInsights.CalculationError.invalidDate
        }

        #if DEBUG && targetEnvironment(simulator)
        if demo {
            guard let start = calendar.date(byAdding: .year, value: -2, to: day.start) else {
                throw ActivityInsights.CalculationError.invalidDate
            }
            let totals = try await readSteps(start..<day.end)
            return ProgressSnapshot(
                report: try ActivityInsights(steps: totals, goal: goal, now: now, calendar: calendar),
                metersToday: Double(totals[day.start, default: 0]) * 0.74,
                canRequestDistance: false
            )
        }
        #endif

        let store = HKHealthStore()
        guard HKHealthStore.isHealthDataAvailable() else {
            throw StepDataProviderError.healthDataUnavailable
        }
        let first = try await earliestStep(in: store)
        let start = min(calendar.startOfDay(for: first ?? day.start), day.start)
        try Task.checkCancellation()
        let totals = try await readSteps(start..<day.end)
        try Task.checkCancellation()
        let distance = HKQuantityType(.distanceWalkingRunning)
        let meters = try? await distanceToday(in: store, type: distance, day: day)
        let status = meters == nil ? try? await store.statusForAuthorizationRequest(toShare: [], read: [distance]) : nil
        try Task.checkCancellation()
        return ProgressSnapshot(
            report: try ActivityInsights(steps: totals, goal: goal, now: now, calendar: calendar),
            metersToday: meters,
            canRequestDistance: status == .shouldRequest
        )
    }

    private static func earliestStep(in store: HKHealthStore) async throws -> Date? {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.stepCount))],
            sortDescriptors: [SortDescriptor(\HKQuantitySample.startDate)],
            limit: 1
        )
        return try await query.result(for: store).first?.startDate
    }

    private static func distanceToday(
        in store: HKHealthStore,
        type: HKQuantityType,
        day: DateInterval
    ) async throws -> Double? {
        let predicate = HKQuery.predicateForSamples(withStart: day.start, end: day.end, options: .strictStartDate)
        let query = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: type, predicate: predicate),
            options: .cumulativeSum
        )
        return try await query.result(for: store)?.sumQuantity()?.doubleValue(for: .meter())
    }
}
