import Foundation

@MainActor
protocol GoalSettingsStoring: AnyObject {
    var goalSteps: Int? { get set }
    var hasRequestedHealthAccess: Bool { get set }
    var isReminderEnabled: Bool { get set }
    var reminderTime: Date { get set }
    var lastGoalNotificationDay: Date? { get set }
}

@MainActor
final class UserDefaultsGoalSettingsStore: GoalSettingsStoring {
    private enum Key {
        static let goalSteps = "goalSteps"
        static let hasRequestedHealthAccess = "hasRequestedHealthAccess"
        static let isReminderEnabled = "isReminderEnabled"
        static let reminderMinutes = "reminderMinutes"
        static let lastGoalNotificationDay = "lastGoalNotificationDay"
    }

    private let defaults: UserDefaults
    private let calendar: Calendar

    init(defaults: UserDefaults = .standard, calendar: Calendar = .autoupdatingCurrent) {
        self.defaults = defaults
        self.calendar = calendar
    }

    var goalSteps: Int? {
        get {
            guard defaults.object(forKey: Key.goalSteps) != nil else { return nil }
            return defaults.integer(forKey: Key.goalSteps)
        }
        set { defaults.set(newValue, forKey: Key.goalSteps) }
    }

    var hasRequestedHealthAccess: Bool {
        get { defaults.bool(forKey: Key.hasRequestedHealthAccess) }
        set { defaults.set(newValue, forKey: Key.hasRequestedHealthAccess) }
    }

    var isReminderEnabled: Bool {
        get { defaults.bool(forKey: Key.isReminderEnabled) }
        set { defaults.set(newValue, forKey: Key.isReminderEnabled) }
    }

    var reminderTime: Date {
        get {
            let defaultMinutes = 10 * 60
            let minutes = defaults.object(forKey: Key.reminderMinutes) == nil
                ? defaultMinutes
                : defaults.integer(forKey: Key.reminderMinutes)
            return time(for: minutes)
        }
        set {
            let components = calendar.dateComponents([.hour, .minute], from: newValue)
            let minutes = (components.hour ?? 10) * 60 + (components.minute ?? 0)
            defaults.set(minutes, forKey: Key.reminderMinutes)
        }
    }

    var lastGoalNotificationDay: Date? {
        get { defaults.object(forKey: Key.lastGoalNotificationDay) as? Date }
        set { defaults.set(newValue, forKey: Key.lastGoalNotificationDay) }
    }

    private func time(for minutes: Int) -> Date {
        let hour = max(0, min(minutes / 60, 23))
        let minute = max(0, min(minutes % 60, 59))
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }
}
