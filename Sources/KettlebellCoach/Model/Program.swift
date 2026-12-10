import Foundation

enum SessionKind: String, Codable {
    case strength, mobility, skill

    var label: String {
        switch self {
        case .strength: "Strength"
        case .mobility: "Mobility"
        case .skill: "Skill practice"
        }
    }
}

/// One exercise inside a session. Exactly one of `reps` or `seconds` is set.
struct SessionItem: Identifiable {
    let exerciseID: String
    var sets: Int
    var reps: Int?
    var seconds: Int?
    var perSide = false
    /// Per-side moves: work only this side today (the other hurts too much to load).
    var onlySide: Side?
    /// Per-side moves: one more set on this side after the rest (a mildly sore side gets an extra stretch).
    var extraSide: Side?
    /// Dial index on the bell, nil for bodyweight and mobility moves.
    var weightIndex: Int?
    var restSeconds = 30

    var id: String { exerciseID }
    var exercise: Exercise { Library.exercise(exerciseID) }

    /// Every set in order, with its side for a per-side move (right, then left).
    var sideSets: [(set: Int, side: Side?)] {
        guard perSide else { return (1...sets).map { ($0, nil) } }
        let sides: [Side] = onlySide.map { [$0] } ?? [.right, .left]
        var all = (1...sets).flatMap { set in sides.map { (set: set, side: Optional($0)) } }
        if let extraSide { all.append((sets + 1, extraSide)) }
        return all
    }

    var amountText: String {
        let amount = reps.map { "\($0) reps" } ?? "\(seconds ?? 0) s"
        guard perSide else { return "\(sets) × \(amount)" }
        let sides = onlySide.map { " \($0.rawValue) side only" } ?? " each side"
        return "\(sets) × \(amount)\(sides)" + (extraSide.map { ", +1 \($0.rawValue)" } ?? "")
    }
}

struct Session: Identifiable {
    let id: String
    let title: String
    let kind: SessionKind
    var items: [SessionItem]

    var swingReps: Int {
        items.filter { $0.exerciseID == Library.swing.id }.reduce(0) { $0 + $1.sets * ($1.reps ?? 0) }
    }

    var minutes: Int { kind == .mobility ? 3 : 5 }
}

struct Slot: Identifiable {
    let index: Int
    /// Reminder time, in minutes after midnight.
    let minute: Int
    let session: Session
    var id: Int { index }

    var timeText: String { Settings.timeText(minute) }

    /// A session started by hand right now (a workout, a redo), outside the schedule.
    static func now(_ session: Session, date: Date = Date()) -> Slot {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return Slot(index: -1, minute: (c.hour ?? 0) * 60 + (c.minute ?? 0), session: session)
    }
}

/// Builds each weekday's sessions from the program week and your progression.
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
        checkIn: CheckIn? = nil, history: [CheckIn] = [], yesterday: [SessionRecord] = [], introduced: Set<String> = [],
        calendar: Calendar = .current
    ) -> DayPlan {
        guard isTrainingDay(date, calendar: calendar) else { return DayPlan(slots: [], notes: []) }
        let week = programWeek(start: start, on: date, calendar: calendar)
        let swingsUnlocked = week > fundamentalsWeeks
        let mobilityOnly = calendar.component(.weekday, from: date) == settings.mobilityOnlyWeekday

        let pattern = mobilityOnly ? ["M1", "M2", "M3"] : ["M1", "SA", "K1", "M2", "SB", "K2", "M3", "SC"]
        let kinds = (0..<settings.slotsPerDay).map { pattern[$0 % pattern.count] }

        let day = max(calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: date)).day ?? 0, 0)
        var sessions = kinds.enumerated().map { i, code in
            session(code, swings: swingsUnlocked, progress: progress, rotation: day * kinds.count + i)
        }
        var notes = addVariety(&sessions, week: week, day: day, introduced: introduced, progress: progress, mobilityOnly: mobilityOnly)
        notes += Tailor.apply(&sessions, checkIn: checkIn, history: history, yesterday: yesterday, seed: day)
        removeExcluded(&sessions)
        if swingsUnlocked { capSwings(&sessions, cap: swingCap(week: week)) }

        let times = settings.slotTimes
        return DayPlan(slots: sessions.enumerated().map { i, s in Slot(index: i, minute: times[i], session: s) }, notes: notes)
    }

    /// Moves the app may use this week: unlocked by week and not switched off.
    private static func unlocked(week: Int) -> [Exercise] {
        Library.all.filter { $0.kind != .mobility && $0.introWeek <= week && !settings.excluded.contains($0.id) }
    }

    /// One more move for the end of a session: one you already know that works what the session didn't
    /// (a category it didn't touch, then the fewest shared main muscles), at your progression amount.
    /// Falls back to any unlocked move while you know too few.
    static func extra(after session: Session, week: Int, introduced: Set<String>, progress: [String: ExerciseProgress]) -> SessionItem? {
        let done = session.items.map(\.exercise)
        let categories = Set(done.map(\.category))
        let muscles = Set(done.flatMap(\.primary))
        let pool = unlocked(week: week).filter { e in !done.contains { $0.id == e.id } }
        let known = pool.filter { introduced.contains($0.id) }
        func rank(_ e: Exercise) -> (Int, Int, Int, String) {
            (categories.contains(e.category) ? 1 : 0, Set(e.primary).intersection(muscles).count, e.level.rawValue, e.id)
        }
        return (known.isEmpty ? pool : known).min { rank($0) < rank($1) }.map { extraItem($0, progress: progress) }
    }

    /// A move added by hand at the end of a session: two sets (one for mobility) at your progression amount.
    static func extraItem(_ e: Exercise, progress: [String: ExerciseProgress]) -> SessionItem {
        item(e, sets: e.kind == .mobility ? 1 : 2, progress: progress, perSide: e.perSide, seconds: e.timed)
    }

    /// Keeps the program growing:
    /// - The first skill session of the day teaches one new unlocked move you haven't done yet (light, few reps).
    /// - Each strength session gets one extra move from the ones you already know, rotating daily by role.
    private static func addVariety(_ sessions: inout [Session], week: Int, day: Int, introduced: Set<String>,
                                   progress: [String: ExerciseProgress], mobilityOnly: Bool) -> [String] {
        guard !mobilityOnly else { return [] }
        var notes: [String] = []
        let pool = unlocked(week: week)
        let base = Set(sessions.flatMap(\.items).map(\.exerciseID))

        if let new = pool.filter({ !introduced.contains($0.id) && !base.contains($0.id) })
            .sorted(by: { ($0.introWeek, $0.level.rawValue, $0.name) < ($1.introWeek, $1.level.rawValue, $1.name) }).first,
           let k = sessions.firstIndex(where: { $0.kind == .skill }) {
            let p = progress[new.id] ?? ExerciseProgress(for: new)
            let amount = new.repRange.lowerBound
            sessions[k] = Session(id: sessions[k].id, title: "New move: \(new.name)", kind: .skill, items: [
                SessionItem(exerciseID: new.id, sets: 2, reps: new.timed ? nil : amount, seconds: new.timed ? amount : nil,
                          perSide: new.perSide, weightIndex: new.kind == .bell ? max(p.weightIndex - 1, 0) : nil, restSeconds: 45),
            ])
            notes.append("New move today: \(new.name). Light weight, few reps: just learn the shape.")
        }

        // Extra role per strength session, in order: SA, SB, SC.
        let roles: [[ExerciseCategory]] = [[.push, .fullBody], [.core, .carry], [.ballistic, .squat, .hinge]]
        var strengthIndex = 0
        for s in sessions.indices where sessions[s].kind == .strength {
            defer { strengthIndex += 1 }
            let cats = roles[strengthIndex % roles.count]
            let inSession = Set(sessions[s].items.map(\.exerciseID))
            let options = pool.filter { introduced.contains($0.id) && cats.contains($0.category) && !inSession.contains($0.id) }
                .sorted { $0.id < $1.id }
            guard !options.isEmpty else { continue }
            let e = options[(day + strengthIndex) % options.count]
            let p = progress[e.id] ?? ExerciseProgress(for: e)
            sessions[s].items.append(SessionItem(
                exerciseID: e.id, sets: 2, reps: e.timed ? nil : p.reps, seconds: e.timed ? p.reps : nil,
                perSide: e.perSide, weightIndex: e.kind == .bell ? p.weightIndex : nil, restSeconds: 45
            ))
        }
        return notes
    }

    /// Drops exercises you've turned off. Leg mobility picks another allowed move; a session left empty becomes mobility.
    private static func removeExcluded(_ sessions: inout [Session]) {
        let off = settings.excluded
        guard !off.isEmpty else { return }
        let lowerAllowed = lowerBodyPool.filter { !off.contains($0.exerciseID) }
        let mobilityAllowed = [Library.chinTuck, Library.scapSqueeze, Library.wallAngel, Library.catCow]
            .filter { !off.contains($0.id) }.map { mobility($0) }
        for s in sessions.indices {
            var items: [SessionItem] = []
            for item in sessions[s].items {
                if !off.contains(item.exerciseID) {
                    items.append(item)
                } else if lowerBodyPool.contains(where: { $0.exerciseID == item.exerciseID }),
                          let swap = lowerAllowed.first(where: { c in !items.contains { $0.exerciseID == c.exerciseID } }) {
                    items.append(swap)
                }
            }
            if items.isEmpty {
                items = Array((mobilityAllowed + lowerAllowed).prefix(3))
                sessions[s] = Session(id: sessions[s].id, title: "Mobility", kind: .mobility, items: items)
            } else {
                sessions[s].items = items
            }
        }
    }

    static func item(_ e: Exercise, sets: Int, progress: [String: ExerciseProgress], perSide: Bool = false, rest: Int = 45, seconds: Bool = false) -> SessionItem {
        let p = progress[e.id] ?? ExerciseProgress(for: e)
        return SessionItem(
            exerciseID: e.id,
            sets: sets,
            reps: seconds ? nil : p.reps,
            seconds: seconds ? p.reps : nil,
            perSide: perSide,
            weightIndex: e.kind == .bell ? p.weightIndex : nil,
            restSeconds: rest
        )
    }

    static func mobility(_ e: Exercise, perSide: Bool = false, seconds: Bool = false) -> SessionItem {
        let reps = e.repRange.lowerBound
        return SessionItem(exerciseID: e.id, sets: 1, reps: seconds ? nil : reps, seconds: seconds ? reps : nil, perSide: perSide, restSeconds: 10)
    }

    /// Hip, thigh, hamstring and ankle moves for sitting all day. Each mobility session gets one, rotating through the day.
    static let lowerBodyPool = [
        mobility(Library.hipFlexorStretch, perSide: true, seconds: true),
        mobility(Library.hamstringStretch, perSide: true, seconds: true),
        mobility(Library.ankleRock, perSide: true),
        mobility(Library.quadStretch, perSide: true, seconds: true),
        mobility(Library.calfStretch, perSide: true, seconds: true),
    ]

    static func lowerBodyMove(_ rotation: Int) -> SessionItem {
        lowerBodyPool[rotation % lowerBodyPool.count]
    }

    /// `rotation` picks the lower-body move for mobility sessions; it differs per slot and per day.
    static func session(_ code: String, swings: Bool, progress p: [String: ExerciseProgress], rotation: Int = 0) -> Session {
        switch code {
        case "M1":
            return Session(id: code, title: "Neck reset + legs", kind: .mobility, items: [
                mobility(Library.chinTuck), mobility(Library.scapSqueeze), lowerBodyMove(rotation),
            ])
        case "M2":
            return Session(id: code, title: "Upper-back opener + legs", kind: .mobility, items: [
                mobility(Library.wallAngel), mobility(Library.thoracicRotation, perSide: true), lowerBodyMove(rotation),
            ])
        case "M3":
            return Session(id: code, title: "Desk unwind + legs", kind: .mobility, items: [
                mobility(Library.catCow), mobility(Library.upperTrapStretch, perSide: true, seconds: true), lowerBodyMove(rotation),
            ])
        case "SA":
            let first = swings
                ? item(Library.swing, sets: 3, progress: p, rest: 60)
                : item(Library.deadlift, sets: 2, progress: p)
            return Session(id: code, title: swings ? "Swings + squats" : "Deadlifts + squats", kind: .strength, items: [
                first, item(Library.gobletSquat, sets: 2, progress: p),
            ])
        case "SB":
            return Session(id: code, title: "Row + carry", kind: .strength, items: [
                item(Library.row, sets: 2, progress: p, perSide: true, rest: 30),
                item(Library.suitcaseMarch, sets: 1, progress: p, perSide: true, rest: 20, seconds: true),
            ])
        case "SC":
            let first = swings
                ? item(Library.swing, sets: 3, progress: p, rest: 60)
                : item(Library.gobletSquat, sets: 2, progress: p)
            return Session(id: code, title: swings ? "Swings + deadlifts" : "Squats + deadlifts", kind: .strength, items: [
                first, item(Library.deadlift, sets: 2, progress: p),
            ])
        case "K1":
            return Session(id: code, title: "Hinge practice", kind: .skill, items: [
                item(Library.hingeDrill, sets: 1, progress: p, rest: 20),
                SessionItem(exerciseID: Library.deadlift.id, sets: 1, reps: 5, weightIndex: max((p[Library.deadlift.id] ?? ExerciseProgress(for: Library.deadlift)).weightIndex - 1, 0), restSeconds: 20),
            ])
        default: // K2
            if swings {
                return Session(id: code, title: "Swing practice", kind: .skill, items: [
                    item(Library.hingeDrill, sets: 1, progress: p, rest: 20),
                    SessionItem(exerciseID: Library.swing.id, sets: 2, reps: 5, weightIndex: (p[Library.swing.id] ?? ExerciseProgress(for: Library.swing)).weightIndex, restSeconds: 45),
                ])
            }
            return Session(id: code, title: "Squat practice", kind: .skill, items: [
                SessionItem(exerciseID: Library.gobletSquat.id, sets: 2, reps: 5, weightIndex: max((p[Library.gobletSquat.id] ?? ExerciseProgress(for: Library.gobletSquat)).weightIndex - 1, 0), restSeconds: 30),
            ])
        }
    }

    /// A workout you can start any time from the dashboard or menu, outside the hourly sessions.
    struct Workout: Identifiable {
        let id: String
        let title: String
        let blurb: String
        let codes: [String]
    }

    static let workouts: [Workout] = [
        Workout(id: "full", title: "Full session", blurb: "All three strength sessions back to back, plus a mobility warm-up. About 20 min.", codes: ["M1", "SA", "SB", "SC"]),
        Workout(id: "SA", title: "Hinge + squat", blurb: "Deadlifts (or swings from week 3) and goblet squats. About 5 min.", codes: ["SA"]),
        Workout(id: "SB", title: "Row + carry", blurb: "Rows and a suitcase march. About 5 min.", codes: ["SB"]),
        Workout(id: "SC", title: "Squat + hinge", blurb: "Goblet squats (or swings) and deadlifts. About 5 min.", codes: ["SC"]),
        Workout(id: "skill", title: "Technique practice", blurb: "Light hinge and squat practice. About 3 min.", codes: ["K1", "K2"]),
        Workout(id: "mobility", title: "Mobility flow", blurb: "Neck, upper back and legs. About 8 min.", codes: ["M1", "M2", "M3"]),
    ]

    /// Builds a workout as one session, using today's week, your weights, exclusions and leg-move rotation.
    static func session(for workout: Workout, start: Date, progress: [String: ExerciseProgress], date: Date = Date()) -> Session {
        let swings = programWeek(start: start, on: date) > fundamentalsWeeks
        let seed = Int(date.timeIntervalSince1970 / 3600)
        var parts = workout.codes.enumerated().map { i, code in session(code, swings: swings, progress: progress, rotation: seed + i) }
        removeExcluded(&parts)
        var items: [SessionItem] = []
        for item in parts.flatMap(\.items) {
            // One block per exercise: a repeat appearance adds sets instead of a second identical block.
            if let i = items.firstIndex(where: { $0.exerciseID == item.exerciseID }) {
                items[i].sets += item.sets
            } else {
                items.append(item)
            }
        }
        let kind: SessionKind = parts.contains { $0.kind == .strength } ? .strength : (parts.first?.kind ?? .mobility)
        return Session(id: "W-\(workout.id)", title: workout.title, kind: kind, items: items)
    }

    /// Trims swing sets, latest session first, until the day fits under the cap.
    private static func capSwings(_ sessions: inout [Session], cap: Int) {
        var total = sessions.reduce(0) { $0 + $1.swingReps }
        for s in sessions.indices.reversed() {
            for i in sessions[s].items.indices where sessions[s].items[i].exerciseID == Library.swing.id {
                let reps = sessions[s].items[i].reps ?? 0
                while total > cap, sessions[s].items[i].sets > 1 {
                    sessions[s].items[i].sets -= 1
                    total -= reps
                }
            }
        }
    }
}

/// Per-exercise progression: the weight and reps (or seconds) the next session asks for. Feedback after each session moves it.
struct ExerciseProgress: Codable, Equatable {
    var weightIndex: Int
    var reps: Int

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

    /// Too easy steps up, too hard steps down: one bell step, the move's rep (or seconds) step, or both. About right keeps it.
    mutating func apply(_ feedback: MoveFeedback, exercise e: Exercise) {
        guard let change = feedback.change, feedback.rating != .right else { return }
        let step = feedback.rating == .tooEasy ? 1 : -1
        if change != .reps, e.kind == .bell { weightIndex = min(max(weightIndex + step, 0), Kettlebell.maxIndex) }
        if change != .weight { reps = max(reps + step * e.repStep, 1) }
    }
}

/// How one move in a finished session felt, and what to change for next time.
struct MoveFeedback: Codable, Equatable {
    enum Change: String, Codable, CaseIterable { case weight, reps, both }

    let exerciseID: String
    var rating: ExerciseProgress.Rating
    /// What goes up (too easy) or down (too hard). Nil when it felt about right.
    var change: Change?

    /// e.g. "More weight" / "Fewer reps" / "Longer": the label for one change on a move.
    static func label(_ change: Change, up: Bool, timed: Bool) -> String {
        switch change {
        case .weight: up ? "More weight" : "Less weight"
        case .reps: timed ? (up ? "Longer" : "Shorter") : (up ? "More reps" : "Fewer reps")
        case .both: "Both"
        }
    }

    /// e.g. "One-arm row (hand on desk): Too easy, next time more weight and more reps".
    var summary: String {
        let e = Library.exercise(exerciseID)
        guard let change, rating != .right else { return "\(e.name): \(rating.label)" }
        let up = rating == .tooEasy
        let what = change == .both
            ? "\(Self.label(.weight, up: up, timed: e.timed)) and \(Self.label(.reps, up: up, timed: e.timed).lowercased())"
            : Self.label(change, up: up, timed: e.timed)
        return "\(e.name): \(rating.label), next time \(what.lowercased())"
    }
}
