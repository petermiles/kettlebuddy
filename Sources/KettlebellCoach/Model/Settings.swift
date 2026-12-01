import Foundation

/// How a due session gets your attention.
enum ReminderStyle: String, Codable, CaseIterable {
    /// A notification first; the session window opens when you click it, or by itself after `graceMinutes`.
    case notifyThenWindow
    /// Only a notification; the session window opens when you click it.
    case notifyOnly
    /// The session window opens straight away.
    case window

    var label: String {
        switch self {
        case .notifyThenWindow: "Notification, then the session window"
        case .notifyOnly: "Notification only"
        case .window: "Open the session window right away"
        }
    }
}

/// Repeating reminders between a start and end time, or a list of exact times.
enum ScheduleMode: String, Codable, CaseIterable {
    case repeating, exactTimes

    var label: String { self == .repeating ? "Repeating" : "Exact times" }
}

/// Things you can change from the dashboard. Saved with the log.
struct Settings: Codable, Equatable {
    /// Repeating schedule: the first reminder is at `startMinute` (minutes after midnight), then one every
    /// `intervalMinutes`, the last one starting before `endMinute`.
    var startMinute = 9 * 60
    var endMinute = 17 * 60
    var intervalMinutes = 60
    var scheduleMode = ScheduleMode.repeating
    /// Exact-times schedule, in minutes after midnight.
    var exactTimes: [Int] = [9 * 60 + 30, 11 * 60, 14 * 60, 16 * 60]
    /// Calendar weekdays with sessions (1 = Sunday … 7 = Saturday).
    var trainingDays: Set<Int> = [2, 3, 4, 5, 6]
    /// Weekday whose sessions are all mobility (0 = none).
    var mobilityOnlyWeekday = 4
    var reminderStyle = ReminderStyle.notifyThenWindow
    /// With `notifyThenWindow`, minutes before the session window opens by itself.
    var graceMinutes = 5
    /// No reminders before this time (nil = not paused). `Date.distantFuture` = until you turn them back on.
    var pausedUntil: Date?
    var voiceEnabled = true
    /// AVSpeechSynthesisVoice identifier; nil = best installed English voice.
    var voiceID: String?
    /// Exercises you never want in a session.
    var excluded: Set<String> = []
    /// Your kettlebells.
    var equipment = Equipment()

    static let intervals = [30, 45, 60, 90, 120, 180]
    static let maxSlots = 24

    /// Reminder times for a training day, in minutes after midnight.
    var slotTimes: [Int] {
        switch scheduleMode {
        case .repeating:
            guard endMinute > startMinute else { return [startMinute] }
            return Array(stride(from: startMinute, to: endMinute, by: max(intervalMinutes, 15)).prefix(Self.maxSlots))
        case .exactTimes:
            return Array(Set(exactTimes)).sorted().prefix(Self.maxSlots).map { $0 }
        }
    }

    var slotsPerDay: Int { slotTimes.count }

    /// End of the window in which slot `index` is due (minutes after midnight): the next reminder's time, or for the
    /// last one the end of the day's schedule (at least an hour after it, at most midnight).
    func windowEnd(_ index: Int) -> Int {
        let times = slotTimes
        if index + 1 < times.count { return times[index + 1] }
        let last = times.last ?? 0
        let end = scheduleMode == .repeating ? max(endMinute, last + intervalMinutes) : last + 120
        return min(max(end, last + 60), 24 * 60)
    }

    func isPaused(at date: Date) -> Bool { pausedUntil.map { date < $0 } ?? false }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case startMinute, endMinute, intervalMinutes, scheduleMode, exactTimes, trainingDays, mobilityOnlyWeekday
        case reminderStyle, graceMinutes, pausedUntil, voiceEnabled, voiceID, excluded, equipment
        // Before minutes and intervals: whole hours, one session an hour.
        case startHour, endHour
    }

    /// Missing keys keep their defaults, so logs saved before a setting existed still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        let legacyStart = try c.decodeIfPresent(Int.self, forKey: .startHour).map { $0 * 60 }
        let legacyEnd = try c.decodeIfPresent(Int.self, forKey: .endHour).map { $0 * 60 }
        startMinute = try c.decodeIfPresent(Int.self, forKey: .startMinute) ?? legacyStart ?? d.startMinute
        endMinute = try c.decodeIfPresent(Int.self, forKey: .endMinute) ?? legacyEnd ?? d.endMinute
        intervalMinutes = try c.decodeIfPresent(Int.self, forKey: .intervalMinutes) ?? d.intervalMinutes
        scheduleMode = try c.decodeIfPresent(ScheduleMode.self, forKey: .scheduleMode) ?? d.scheduleMode
        exactTimes = try c.decodeIfPresent([Int].self, forKey: .exactTimes) ?? d.exactTimes
        trainingDays = try c.decodeIfPresent(Set<Int>.self, forKey: .trainingDays) ?? d.trainingDays
        mobilityOnlyWeekday = try c.decodeIfPresent(Int.self, forKey: .mobilityOnlyWeekday) ?? d.mobilityOnlyWeekday
        reminderStyle = try c.decodeIfPresent(ReminderStyle.self, forKey: .reminderStyle) ?? d.reminderStyle
        graceMinutes = try c.decodeIfPresent(Int.self, forKey: .graceMinutes) ?? d.graceMinutes
        pausedUntil = try c.decodeIfPresent(Date.self, forKey: .pausedUntil)
        voiceEnabled = try c.decodeIfPresent(Bool.self, forKey: .voiceEnabled) ?? d.voiceEnabled
        voiceID = try c.decodeIfPresent(String.self, forKey: .voiceID)
        excluded = try c.decodeIfPresent(Set<String>.self, forKey: .excluded) ?? d.excluded
        equipment = try c.decodeIfPresent(Equipment.self, forKey: .equipment) ?? d.equipment
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(startMinute, forKey: .startMinute)
        try c.encode(endMinute, forKey: .endMinute)
        try c.encode(intervalMinutes, forKey: .intervalMinutes)
        try c.encode(scheduleMode, forKey: .scheduleMode)
        try c.encode(exactTimes, forKey: .exactTimes)
        try c.encode(trainingDays, forKey: .trainingDays)
        try c.encode(mobilityOnlyWeekday, forKey: .mobilityOnlyWeekday)
        try c.encode(reminderStyle, forKey: .reminderStyle)
        try c.encode(graceMinutes, forKey: .graceMinutes)
        try c.encodeIfPresent(pausedUntil, forKey: .pausedUntil)
        try c.encode(voiceEnabled, forKey: .voiceEnabled)
        try c.encodeIfPresent(voiceID, forKey: .voiceID)
        try c.encode(excluded, forKey: .excluded)
        try c.encode(equipment, forKey: .equipment)
    }

    static let weekdayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    /// "9:30 AM" for 570 minutes after midnight.
    static func timeText(_ minute: Int) -> String {
        let h = (minute / 60) % 24, m = minute % 60
        let h12 = h % 12 == 0 ? 12 : h % 12
        return String(format: "%d:%02d %@", h12, m, h < 12 ? "AM" : "PM")
    }
}

/// A dated snapshot of an exercise's reps and weight, for the progress chart.
struct ProgressEntry: Codable {
    let date: Date
    let exerciseID: String
    var weightIndex: Int
    let reps: Int
}
