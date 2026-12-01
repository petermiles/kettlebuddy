import Foundation

enum SnackKind: String, Codable {
    case strength, mobility, skill

    var label: String {
        switch self {
        case .strength: "Strength"
        case .mobility: "Mobility"
        case .skill: "Skill practice"
        }
    }
}

/// One exercise inside a snack. Exactly one of `reps` or `seconds` is set.
struct SnackItem: Identifiable {
    let exerciseID: String
    var sets: Int
    var reps: Int?
    var seconds: Int?
    var perSide = false
    /// Dial index on the bell, nil for bodyweight and mobility moves.
    var weightIndex: Int?
    var restSeconds = 30

    var id: String { exerciseID }
    var exercise: Exercise { Library.exercise(exerciseID) }

    var amountText: String {
        let amount = reps.map { "\($0) reps" } ?? "\(seconds ?? 0) s"
        return "\(sets) × \(amount)\(perSide ? " each side" : "")"
    }
}

struct Snack: Identifiable {
    let id: String
    let title: String
    let kind: SnackKind
    var items: [SnackItem]

    var swingReps: Int {
        items.filter { $0.exerciseID == Library.swing.id }.reduce(0) { $0 + $1.sets * ($1.reps ?? 0) }
    }

    var minutes: Int { kind == .mobility ? 3 : 5 }
}

struct Slot: Identifiable {
    let index: Int
    /// Reminder time, in minutes after midnight.
    let minute: Int
    let snack: Snack
    var id: Int { index }

    var timeText: String { Settings.timeText(minute) }

    /// A snack started by hand right now (a workout, a redo), outside the schedule.
    static func now(_ snack: Snack, date: Date = Date()) -> Slot {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Slot(index: -1, minute: (c.hour ?? 0) * 60 + (c.minute ?? 0), snack: snack)
    }
}

/// Builds each weekday's snacks from the program week and your progression.
enum Program {
    /// Your settings (hours, days, exclusions). The store sets this on load and whenever you change them.
    static var settings = Settings()
    static let fundamentalsWeeks = 2

    static func isTrainingDay(_ date: Date, calendar: Calendar = .current) -> Bool {
        settings.trainingDays.contains(calendar.component(.weekday, from: date))
    }

    static func programWeek(start: Date, on date: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day ?? 0
        return max(days, 0) / 7 + 1
    }

    /// Most swing reps allowed in one day: 60 in week 3, +10 a week, capped at 150.
    static func swingCap(week: Int) -> Int {
        min(60 + max(week - 3, 0) * 10, 150)
    }

    struct DayPlan {
        var slots: [Slot]
        /// Why today's plan differs from the standard one (from the morning check-in and recent days).
        var notes: [String]
    }

    static func plan(
        for date: Date, start: Date, progress: [String: ExerciseProgress],
        checkIn: CheckIn? = nil, history: [CheckIn] = [], yesterday: [SnackRecord] = [], introduced: Set<String> = [],
        calendar: Calendar = .current
    ) -> DayPlan {
        guard isTrainingDay(date, calendar: calendar) else { return DayPlan(slots: [], notes: []) }
        let week = programWeek(start: start, on: date, calendar: calendar)
        let swingsUnlocked = week > fundamentalsWeeks
        let mobilityOnly = calendar.component(.weekday, from: date) == settings.mobilityOnlyWeekday

        let pattern = mobilityOnly ? ["M1", "M2", "M3"] : ["M1", "SA", "K1", "M2", "SB", "K2", "M3", "SC"]
        let kinds = (0..<settings.slotsPerDay).map { pattern[$0 % pattern.count] }

        let day = max(calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day ?? 0, 0)
        var snacks = kinds.enumerated().map { i, code in
            snack(code, swings: swingsUnlocked, progress: progress, rotation: day * kinds.count + i)
        }
        var notes = addVariety(&snacks, week: week, day: day, introduced: introduced, progress: progress, mobilityOnly: mobilityOnly)
        notes += Tailor.apply(&snacks, checkIn: checkIn, history: history, yesterday: yesterday, seed: day)
        removeExcluded(&snacks)
        if swingsUnlocked { capSwings(&snacks, cap: swingCap(week: week)) }

        let times = settings.slotTimes
        return DayPlan(slots: snacks.enumerated().map { i, s in Slot(index: i, minute: times[i], snack: s) }, notes: notes)
    }

    /// Moves the app may use this week: unlocked by week and not switched off.
    private static func unlocked(week: Int) -> [Exercise] {
        Library.all.filter { $0.kind != .mobility && $0.introWeek <= week && !settings.excluded.contains($0.id) }
    }

    /// Keeps the program growing:
    /// - The first skill snack of the day teaches one new unlocked move you haven't done yet (light, few reps).
    /// - Each strength snack gets one extra move from the ones you already know, rotating daily by role.
    private static func addVariety(_ snacks: inout [Snack], week: Int, day: Int, introduced: Set<String>,
                                   progress: [String: ExerciseProgress], mobilityOnly: Bool) -> [String] {
        guard !mobilityOnly else { return [] }
        var notes: [String] = []
        let pool = unlocked(week: week)
        let base = Set(snacks.flatMap(\.items).map(\.exerciseID))

        if let new = pool.filter({ !introduced.contains($0.id) && !base.contains($0.id) })
            .sorted(by: { ($0.introWeek, $0.level.rawValue, $0.name) < ($1.introWeek, $1.level.rawValue, $1.name) }).first,
           let k = snacks.firstIndex(where: { $0.kind == .skill }) {
            let p = progress[new.id] ?? ExerciseProgress(for: new)
            let amount = new.repRange.lowerBound
            snacks[k] = Snack(id: snacks[k].id, title: "New move: \(new.name)", kind: .skill, items: [
                SnackItem(exerciseID: new.id, sets: 2, reps: new.timed ? nil : amount, seconds: new.timed ? amount : nil,
                          perSide: new.perSide, weightIndex: new.kind == .bell ? max(p.weightIndex - 1, 0) : nil, restSeconds: 45),
            ])
            notes.append("New move today: \(new.name). Light weight, few reps: just learn the shape.")
        }

        // Extra role per strength snack, in order: SA, SB, SC.
        let roles: [[ExerciseCategory]] = [[.push, .fullBody], [.core, .carry], [.ballistic, .squat, .hinge]]
        var strengthIndex = 0
        for s in snacks.indices where snacks[s].kind == .strength {
            defer { strengthIndex += 1 }
            let cats = roles[strengthIndex % roles.count]
            let inSnack = Set(snacks[s].items.map(\.exerciseID))
            let options = pool.filter { introduced.contains($0.id) && cats.contains($0.category) && !inSnack.contains($0.id) }
                .sorted { $0.id < $1.id }
            guard !options.isEmpty else { continue }
            let e = options[(day + strengthIndex) % options.count]
            let p = progress[e.id] ?? ExerciseProgress(for: e)
            snacks[s].items.append(SnackItem(
                exerciseID: e.id, sets: 2, reps: e.timed ? nil : p.reps, seconds: e.timed ? p.reps : nil,
                perSide: e.perSide, weightIndex: e.kind == .bell ? p.weightIndex : nil, restSeconds: 45
            ))
        }
        return notes
    }

    /// Drops exercises you've turned off. Leg mobility picks another allowed move; a snack left empty becomes mobility.
    private static func removeExcluded(_ snacks: inout [Snack]) {
        let off = settings.excluded
        guard !off.isEmpty else { return }
        let lowerAllowed = lowerBodyPool.filter { !off.contains($0.exerciseID) }
        let mobilityAllowed = [Library.chinTuck, Library.scapSqueeze, Library.wallAngel, Library.catCow]
            .filter { !off.contains($0.id) }.map { mobility($0) }
        for s in snacks.indices {
            var items: [SnackItem] = []
            for item in snacks[s].items {
                if !off.contains(item.exerciseID) {
                    items.append(item)
                } else if lowerBodyPool.contains(where: { $0.exerciseID == item.exerciseID }),
                          let swap = lowerAllowed.first(where: { c in !items.contains { $0.exerciseID == c.exerciseID } }) {
                    items.append(swap)
                }
            }
            if items.isEmpty {
                items = Array((mobilityAllowed + lowerAllowed).prefix(3))
                snacks[s] = Snack(id: snacks[s].id, title: "Mobility", kind: .mobility, items: items)
            } else {
                snacks[s].items = items
            }
        }
    }

    static func item(_ e: Exercise, sets: Int, progress: [String: ExerciseProgress], perSide: Bool = false, rest: Int = 45, seconds: Bool = false) -> SnackItem {
        let p = progress[e.id] ?? ExerciseProgress(for: e)
        return SnackItem(
            exerciseID: e.id,
            sets: sets,
            reps: seconds ? nil : p.reps,
            seconds: seconds ? p.reps : nil,
            perSide: perSide,
            weightIndex: e.kind == .bell ? p.weightIndex : nil,
            restSeconds: rest
        )
    }

    static func mobility(_ e: Exercise, perSide: Bool = false, seconds: Bool = false) -> SnackItem {
        let reps = e.repRange.lowerBound
        return SnackItem(exerciseID: e.id, sets: 1, reps: seconds ? nil : reps, seconds: seconds ? reps : nil, perSide: perSide, restSeconds: 10)
    }

    /// Hip, thigh, hamstring and ankle moves for sitting all day. Each mobility snack gets one, rotating through the day.
    static let lowerBodyPool = [
        mobility(Library.hipFlexorStretch, perSide: true, seconds: true),
        mobility(Library.hamstringStretch, perSide: true, seconds: true),
        mobility(Library.ankleRock, perSide: true),
        mobility(Library.quadStretch, perSide: true, seconds: true),
        mobility(Library.calfStretch, perSide: true, seconds: true),
    ]

    static func lowerBodyMove(_ rotation: Int) -> SnackItem {
        lowerBodyPool[rotation % lowerBodyPool.count]
    }

    /// `rotation` picks the lower-body move for mobility snacks; it differs per slot and per day.
    static func snack(_ code: String, swings: Bool, progress p: [String: ExerciseProgress], rotation: Int = 0) -> Snack {
        switch code {
        case "M1":
            return Snack(id: code, title: "Neck reset + legs", kind: .mobility, items: [
                mobility(Library.chinTuck), mobility(Library.scapSqueeze), lowerBodyMove(rotation),
            ])
        case "M2":
            return Snack(id: code, title: "Upper-back opener + legs", kind: .mobility, items: [
                mobility(Library.wallAngel), mobility(Library.thoracicRotation, perSide: true), lowerBodyMove(rotation),
            ])
        case "M3":
            return Snack(id: code, title: "Desk unwind + legs", kind: .mobility, items: [
                mobility(Library.catCow), mobility(Library.upperTrapStretch, perSide: true, seconds: true), lowerBodyMove(rotation),
            ])
        case "SA":
            let first = swings
                ? item(Library.swing, sets: 3, progress: p, rest: 60)
                : item(Library.deadlift, sets: 2, progress: p)
            return Snack(id: code, title: swings ? "Swings + squats" : "Deadlifts + squats", kind: .strength, items: [
                first, item(Library.gobletSquat, sets: 2, progress: p),
            ])
        case "SB":
            return Snack(id: code, title: "Row + carry", kind: .strength, items: [
                item(Library.row, sets: 2, progress: p, perSide: true, rest: 30),
                item(Library.suitcaseMarch, sets: 1, progress: p, perSide: true, rest: 20, seconds: true),
            ])
        case "SC":
            let first = swings
                ? item(Library.swing, sets: 3, progress: p, rest: 60)
                : item(Library.gobletSquat, sets: 2, progress: p)
            return Snack(id: code, title: swings ? "Swings + deadlifts" : "Squats + deadlifts", kind: .strength, items: [
                first, item(Library.deadlift, sets: 2, progress: p),
            ])
        case "K1":
            return Snack(id: code, title: "Hinge practice", kind: .skill, items: [
                item(Library.hingeDrill, sets: 1, progress: p, rest: 20),
                SnackItem(exerciseID: Library.deadlift.id, sets: 1, reps: 5, weightIndex: max((p[Library.deadlift.id] ?? ExerciseProgress(for: Library.deadlift)).weightIndex - 1, 0), restSeconds: 20),
            ])
        default: // K2
            if swings {
                return Snack(id: code, title: "Swing practice", kind: .skill, items: [
                    item(Library.hingeDrill, sets: 1, progress: p, rest: 20),
                    SnackItem(exerciseID: Library.swing.id, sets: 2, reps: 5, weightIndex: (p[Library.swing.id] ?? ExerciseProgress(for: Library.swing)).weightIndex, restSeconds: 45),
                ])
            }
            return Snack(id: code, title: "Squat practice", kind: .skill, items: [
                SnackItem(exerciseID: Library.gobletSquat.id, sets: 2, reps: 5, weightIndex: max((p[Library.gobletSquat.id] ?? ExerciseProgress(for: Library.gobletSquat)).weightIndex - 1, 0), restSeconds: 30),
            ])
        }
    }

    /// A workout you can start any time from the dashboard or menu, outside the hourly snacks.
    struct Workout: Identifiable {
        let id: String
        let title: String
        let blurb: String
        let codes: [String]
    }

    static let workouts: [Workout] = [
        Workout(id: "full", title: "Full session", blurb: "All three strength snacks back to back, plus a mobility warm-up. About 20 min.", codes: ["M1", "SA", "SB", "SC"]),
        Workout(id: "SA", title: "Hinge + squat", blurb: "Deadlifts (or swings from week 3) and goblet squats. About 5 min.", codes: ["SA"]),
        Workout(id: "SB", title: "Row + carry", blurb: "Rows and a suitcase march. About 5 min.", codes: ["SB"]),
        Workout(id: "SC", title: "Squat + hinge", blurb: "Goblet squats (or swings) and deadlifts. About 5 min.", codes: ["SC"]),
        Workout(id: "skill", title: "Technique practice", blurb: "Light hinge and squat practice. About 3 min.", codes: ["K1", "K2"]),
        Workout(id: "mobility", title: "Mobility flow", blurb: "Neck, upper back and legs. About 8 min.", codes: ["M1", "M2", "M3"]),
    ]

    /// Builds a workout as one snack, using today's week, your weights, exclusions and leg-move rotation.
    static func snack(for workout: Workout, start: Date, progress: [String: ExerciseProgress], date: Date = Date()) -> Snack {
        let swings = programWeek(start: start, on: date) > fundamentalsWeeks
        let seed = Int(date.timeIntervalSince1970 / 3600)
        var parts = workout.codes.enumerated().map { i, code in snack(code, swings: swings, progress: progress, rotation: seed + i) }
        removeExcluded(&parts)
        var items: [SnackItem] = []
        for item in parts.flatMap(\.items) {
            // One block per exercise: a repeat appearance adds sets instead of a second identical block.
            if let i = items.firstIndex(where: { $0.exerciseID == item.exerciseID }) {
                items[i].sets += item.sets
            } else {
                items.append(item)
            }
        }
        let kind: SnackKind = parts.contains { $0.kind == .strength } ? .strength : (parts.first?.kind ?? .mobility)
        return Snack(id: "W-\(workout.id)", title: workout.title, kind: kind, items: items)
    }

    /// Trims swing sets, latest snack first, until the day fits under the cap.
    private static func capSwings(_ snacks: inout [Snack], cap: Int) {
        var total = snacks.reduce(0) { $0 + $1.swingReps }
        for s in snacks.indices.reversed() {
            for i in snacks[s].items.indices where snacks[s].items[i].exerciseID == Library.swing.id {
                let reps = snacks[s].items[i].reps ?? 0
                while total > cap, snacks[s].items[i].sets > 1 {
                    snacks[s].items[i].sets -= 1
                    total -= reps
                }
            }
        }
    }
}

/// Per-exercise progression: reps climb through the rep range, then the bell goes up one dial step.
struct ExerciseProgress: Codable, Equatable {
    var weightIndex: Int
    var reps: Int
    var easyStreak = 0

    init(for exercise: Exercise) {
        weightIndex = Kettlebell.startIndex(exercise.startWeight)
        reps = exercise.repRange.lowerBound
    }

    enum Rating: String, Codable, CaseIterable {
        case tooEasy, right, tooHard

        var label: String {
            switch self {
            case .tooEasy: "Too easy"
            case .right: "About right"
            case .tooHard: "Too hard"
            }
        }
    }

    /// Two "too easy" ratings in a row add reps (or a dial step at the top of the range). "Too hard" backs off at once.
    mutating func apply(_ rating: Rating, exercise e: Exercise) {
        switch rating {
        case .right:
            easyStreak = 0
        case .tooEasy:
            easyStreak += 1
            guard easyStreak >= 2 else { return }
            easyStreak = 0
            if reps + e.repStep <= e.repRange.upperBound {
                reps += e.repStep
            } else if e.kind == .bell, weightIndex < Kettlebell.maxIndex {
                weightIndex += 1
                reps = e.repRange.lowerBound
            }
        case .tooHard:
            easyStreak = 0
            if reps - e.repStep >= e.repRange.lowerBound {
                reps -= e.repStep
            } else if e.kind == .bell, weightIndex > 0 {
                weightIndex -= 1
                reps = e.repRange.upperBound
            }
        }
    }
}
