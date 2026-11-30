import Foundation

/// Things you can change from the dashboard. Saved with the log.
struct Settings: Codable, Equatable {
    /// First snack starts at this hour; the last one starts the hour before `endHour`.
    var startHour = 9
    var endHour = 17
    /// Calendar weekdays with snacks (1 = Sunday … 7 = Saturday).
    var trainingDays: Set<Int> = [2, 3, 4, 5, 6]
    /// Weekday whose snacks are all mobility (0 = none).
    var mobilityOnlyWeekday = 4
    var voiceEnabled = true
    /// AVSpeechSynthesisVoice identifier; nil = best installed English voice.
    var voiceID: String?
    /// Exercises you never want in a snack.
    var excluded: Set<String> = []

    var slotsPerDay: Int { max(endHour - startHour, 0) }

    static let weekdayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    static func hourText(_ h: Int) -> String {
        let h12 = h % 12 == 0 ? 12 : h % 12
        return "\(h12) \(h < 12 ? "AM" : "PM")"
    }
}

/// A dated snapshot of an exercise's reps and weight, for the progress chart.
struct ProgressEntry: Codable {
    let date: Date
    let exerciseID: String
    let weightIndex: Int
    let reps: Int
}
