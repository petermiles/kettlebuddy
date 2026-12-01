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
    /// Your kettlebells.
    var equipment = Equipment()

    var slotsPerDay: Int { max(endHour - startHour, 0) }

    init() {}

    /// Missing keys keep their defaults, so logs saved before a setting existed still load.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        startHour = try c.decodeIfPresent(Int.self, forKey: .startHour) ?? d.startHour
        endHour = try c.decodeIfPresent(Int.self, forKey: .endHour) ?? d.endHour
        trainingDays = try c.decodeIfPresent(Set<Int>.self, forKey: .trainingDays) ?? d.trainingDays
        mobilityOnlyWeekday = try c.decodeIfPresent(Int.self, forKey: .mobilityOnlyWeekday) ?? d.mobilityOnlyWeekday
        voiceEnabled = try c.decodeIfPresent(Bool.self, forKey: .voiceEnabled) ?? d.voiceEnabled
        voiceID = try c.decodeIfPresent(String.self, forKey: .voiceID)
        excluded = try c.decodeIfPresent(Set<String>.self, forKey: .excluded) ?? d.excluded
        equipment = try c.decodeIfPresent(Equipment.self, forKey: .equipment) ?? d.equipment
    }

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
    var weightIndex: Int
    let reps: Int
}
