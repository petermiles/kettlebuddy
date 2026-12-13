import Foundation
import Observation

struct SessionRecord: Codable, Identifiable {
    enum Status: String, Codable { case done, skipped, missed }

    var id: String { "\(day)#\(slot)" }
    let day: String // yyyy-MM-dd, local time
    let slot: Int
    let sessionID: String
    let title: String
    let kind: SessionKind
    let status: Status
    var reason: String?
    /// One rating for the whole session, from logs written before moves were rated one by one.
    var rating: ExerciseProgress.Rating?
    /// How each move felt and what changes next time, in session order.
    var feedback: [MoveFeedback]?
    var swingReps = 0
    var minutes = 0
    /// What the session contained, e.g. "Kettlebell deadlift · 2 × 6 reps @ 17.9 lb". Optional for older logs.
    var items: [String]?
    let at: Date

    // Logs store the session id under its original name.
    private enum CodingKeys: String, CodingKey {
        case day, slot, title, kind, status, reason, rating, feedback, swingReps, minutes, items, at
        case sessionID = "snackID"
    }

    var feltTooHard: Bool { rating == .tooHard || feedback?.contains { $0.rating == .tooHard } == true }
}

private struct StoreFile: Codable {
    var startDate: Date
    var records: [SessionRecord]
    var progress: [String: ExerciseProgress]
    /// Optional so logs written before check-ins existed still load.
    var checkIns: [CheckIn]?
    var settings: Settings?
    var progressHistory: [ProgressEntry]?
    var customWorkouts: [CustomWorkout]?
    var reminders: [String: ReminderState]?
    /// The first-run setup has been shown to the end. Missing in logs from before it existed: those installs are set up.
    var onboardingDone: Bool?
}

/// What has happened with one scheduled reminder today, so a restart never repeats it.
struct ReminderState: Codable {
    /// When the reminder first went out (notification or window).
    var promptedAt: Date?
    /// The session window has been opened for it.
    var windowOpened = false
    var snoozes = 0
    var snoozedUntil: Date?
}

/// Everything the app remembers, in ~/Library/Application Support/KettlebellCoach/log.json.
@Observable
final class Store {
    static let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("KettlebellCoach", isDirectory: true)
    private static let file = directory.appendingPathComponent("log.json")

    /// Days that count toward the streak need at least this many finished sessions.
    static let streakThreshold = 4

    private(set) var startDate: Date
    private(set) var records: [SessionRecord]
    private(set) var progress: [String: ExerciseProgress]
    private(set) var checkIns: [CheckIn]
    private(set) var settings: Settings
    private(set) var progressHistory: [ProgressEntry]
    private(set) var customWorkouts: [CustomWorkout]
    /// Today's reminders, keyed "yyyy-MM-dd#slot".
    private(set) var reminders: [String: ReminderState]
    /// The first-run setup (UI/Onboarding.swift) has been finished. False on a new install until its last step.
    private(set) var onboardingDone = true
    /// Debug `--onboarding` runs change nothing on disk.
    static let readOnly = CommandLine.arguments.contains("--onboarding")

    init() {
        let data = try? Data(contentsOf: Self.file)
        if let data, let saved = try? Self.decoder.decode(StoreFile.self, from: data) {
            startDate = saved.startDate
            records = saved.records
            progress = saved.progress
            checkIns = saved.checkIns ?? []
            settings = saved.settings ?? Settings()
            progressHistory = saved.progressHistory ?? []
            customWorkouts = saved.customWorkouts ?? []
            reminders = saved.reminders ?? [:]
            onboardingDone = saved.onboardingDone ?? true
        } else {
            // A log that exists but can't be read is kept aside rather than overwritten.
            if data != nil {
                let backup = Self.directory.appendingPathComponent("log-unreadable-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.copyItem(at: Self.file, to: backup)
            }
            onboardingDone = data != nil
            startDate = Date()
            records = []
            progress = [:]
            checkIns = []
            settings = Settings()
            progressHistory = []
            customWorkouts = []
            reminders = [:]
            save()
        }
        Program.settings = settings
        Store.current = self
        HealthExport.sync(records)
    }

    func completeOnboarding() {
        guard !onboardingDone else { return }
        onboardingDone = true
        save()
    }

    func updateSettings(_ change: (inout Settings) -> Void) {
        let oldEquipment = settings.equipment
        change(&settings)
        settings.endMinute = max(settings.endMinute, settings.startMinute + 30)
        Program.settings = settings
        if settings.equipment != oldEquipment { remapWeights(from: oldEquipment) }
        save()
    }

    func updateReminder(_ key: String, _ change: (inout ReminderState) -> Void) {
        var r = reminders[key] ?? ReminderState()
        change(&r)
        let today = Self.dayKey(Date())
        reminders = reminders.filter { $0.key.hasPrefix(today) }
        reminders[key] = r
        save()
    }

    /// After you change your kettlebells, every stored weight moves to the nearest bell you now have.
    private func remapWeights(from old: Equipment) {
        func remap(_ i: Int) -> Int { Kettlebell.index(nearestPounds: Kettlebell.pounds(i, in: old)) }
        progress = progress.mapValues { var p = $0; p.weightIndex = remap(p.weightIndex); return p }
        for i in progressHistory.indices { progressHistory[i].weightIndex = remap(progressHistory[i].weightIndex) }
        for w in customWorkouts.indices {
            for i in customWorkouts[w].items.indices {
                customWorkouts[w].items[i].weightIndex = customWorkouts[w].items[i].weightIndex.map(remap)
            }
        }
    }

    /// Set an exercise's weight and reps by hand (dashboard).
    func setProgress(_ exerciseID: String, weightIndex: Int, reps: Int) {
        var p = progress[exerciseID] ?? ExerciseProgress(for: Library.exercise(exerciseID))
        p.weightIndex = min(max(weightIndex, 0), Kettlebell.maxIndex)
        p.reps = max(reps, 1)
        progress[exerciseID] = p
        progressHistory.append(ProgressEntry(date: Date(), exerciseID: exerciseID, weightIndex: p.weightIndex, reps: p.reps))
        save()
    }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    func checkIn(for date: Date) -> CheckIn? {
        let day = Self.dayKey(date)
        return checkIns.last { $0.day == day }
    }

    func saveCheckIn(_ checkIn: CheckIn) {
        checkIns.removeAll { $0.day == checkIn.day }
        checkIns.append(checkIn)
        save()
    }

    /// Today's sessions, tailored to today's check-in, the week's earlier check-ins and how the last training day felt.
    func plan(for date: Date) -> Program.DayPlan {
        let cal = Calendar.current
        var prev = cal.date(byAdding: .day, value: -1, to: date)!
        for _ in 0..<7 where !Program.isTrainingDay(prev) { prev = cal.date(byAdding: .day, value: -1, to: prev)! }
        let prevKey = Self.dayKey(prev)
        let today = Self.dayKey(date)
        return Program.plan(
            for: date, start: startDate, progress: progress,
            checkIn: checkIn(for: date),
            history: Array(checkIns.filter { $0.day < today }.suffix(10)),
            yesterday: records.filter { $0.day == prevKey },
            introduced: introducedExercises
        )
    }

    /// Exercises you've done at least once (from finished sessions' item lines "Name · ..."). New moves are introduced from outside this set.
    var introducedExercises: Set<String> {
        let names = Set(records.filter { $0.status == .done }.flatMap { $0.items ?? [] }.compactMap { $0.components(separatedBy: " · ").first })
        return Set(Library.all.filter { names.contains($0.name) }.map(\.id))
    }

    /// The move "Want one more?" offers at the end of `session`.
    func suggestedExtra(after session: Session, on date: Date = Date()) -> SessionItem? {
        Program.extra(after: session, week: Program.programWeek(start: startDate, on: date),
                      introduced: introducedExercises, progress: progress)
    }

    /// Inserts a workout, or replaces the one with the same id.
    func saveCustomWorkout(_ workout: CustomWorkout) {
        if let i = customWorkouts.firstIndex(where: { $0.id == workout.id }) {
            customWorkouts[i] = workout
        } else {
            customWorkouts.append(workout)
        }
        save()
    }

    func deleteCustomWorkout(id: UUID) {
        customWorkouts.removeAll { $0.id == id }
        save()
    }

    func slots(for date: Date) -> [Slot] {
        plan(for: date).slots
    }

    func record(day: String, slot: Int) -> SessionRecord? {
        records.last { $0.day == day && $0.slot == slot }
    }

    /// Slot indexes at or above this are extra sessions (redos, workouts started from the dashboard).
    static let extraSlotBase = 100

    /// The app's one store, for small controls (like the overlay's mute button) that aren't handed it.
    private(set) static weak var current: Store?

    /// Logs a session. Finishing a session that was missed or skipped earlier today replaces that record (made up).
    /// Otherwise a slot that's already logged (a redo) or a negative index (a workout started by hand)
    /// is stored as an extra session on its own index, so the schedule's record stays as it was.
    /// `usedWeights` (exercise id → dial index) replaces the planned weight where you used a different one.
    /// `feedback` moves each rated move's progression up or down from there. `extraItems` are moves added at the end.
    func log(_ status: SessionRecord.Status, slot: Slot, on date: Date, reason: String? = nil, feedback: [MoveFeedback] = [],
             usedWeights: [String: Int] = [:], extraItems: [SessionItem] = []) {
        let day = Self.dayKey(date)
        var session = slot.session
        session.items += extraItems
        for i in session.items.indices {
            if let w = usedWeights[session.items[i].exerciseID] { session.items[i].weightIndex = w }
        }
        var index = slot.index
        if index >= 0, status == .done,
           let made = records.firstIndex(where: { $0.day == day && $0.slot == index && $0.status != .done }) {
            records.remove(at: made)
        }
        if index < 0 || record(day: day, slot: index) != nil {
            guard status != .missed else { return }
            index = Self.extraSlotBase + records.filter { $0.day == day && $0.slot >= Self.extraSlotBase }.count
        }
        records.append(SessionRecord(
            day: day, slot: index, sessionID: session.id, title: session.title, kind: session.kind,
            status: status, reason: reason, feedback: feedback.isEmpty ? nil : feedback,
            swingReps: status == .done ? session.swingReps : 0,
            minutes: status == .done ? session.minutes : 0,
            items: session.itemLines,
            at: Date()
        ))
        if status == .done {
            for item in session.items where item.exercise.kind != .mobility {
                let note = feedback.first { $0.exerciseID == item.exerciseID }
                let used = usedWeights[item.exerciseID]
                guard note != nil || used != nil else { continue }
                let old = progress[item.exerciseID] ?? ExerciseProgress(for: item.exercise)
                var p = old
                // Adjust from what you actually lifted: a changed weight becomes the new starting point.
                if let used { p.weightIndex = used }
                if let note { p.apply(note, exercise: item.exercise) }
                if p != old {
                    progressHistory.append(ProgressEntry(date: Date(), exerciseID: item.exerciseID, weightIndex: p.weightIndex, reps: p.reps))
                }
                progress[item.exerciseID] = p
            }
        }
        save()
        if status == .done { HealthExport.sync(records) }
    }

    func doneCount(on date: Date) -> Int {
        let day = Self.dayKey(date)
        return records.filter { $0.day == day && $0.status == .done }.count
    }

    /// Consecutive training days with at least `streakThreshold` sessions done. Today counts once it qualifies
    /// and never breaks the streak while it's still in progress.
    func streak(now: Date = Date()) -> Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: now)
        var count = 0
        if Program.isTrainingDay(day), doneCount(on: day) >= Self.streakThreshold { count += 1 }
        day = cal.date(byAdding: .day, value: -1, to: day)!
        while day >= cal.startOfDay(for: startDate) {
            if Program.isTrainingDay(day) {
                guard doneCount(on: day) >= Self.streakThreshold else { break }
                count += 1
            }
            day = cal.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }

    struct WeekTotals { var sessions = 0, swings = 0, minutes = 0, skipped = 0 }

    func weekTotals(now: Date = Date()) -> WeekTotals {
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: now) else { return WeekTotals() }
        var t = WeekTotals()
        for r in records where r.at >= week.start && r.at < week.end {
            switch r.status {
            case .done: t.sessions += 1; t.swings += r.swingReps; t.minutes += r.minutes
            case .skipped: t.skipped += 1
            case .missed: break
            }
        }
        return t
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private func save() {
        guard !Self.readOnly else { return }
        do {
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            let data = try Self.encoder.encode(StoreFile(
                startDate: startDate, records: records, progress: progress, checkIns: checkIns,
                settings: settings, progressHistory: progressHistory, customWorkouts: customWorkouts, reminders: reminders,
                onboardingDone: onboardingDone
            ))
            try data.write(to: Self.file, options: .atomic)
            Self.mirror(data)
        } catch {
            NSLog("KettlebellCoach: failed to save log: \(error)")
        }
    }

    /// A copy of the log in iCloud Drive/Kettlebell Buddy/log.json, so the web app on a phone can import it from Files.
    private static func mirror(_ data: Data) {
        let folder = HealthExport.folder.deletingLastPathComponent()
        // No iCloud Drive on this Mac: nothing to copy to.
        guard FileManager.default.fileExists(atPath: folder.deletingLastPathComponent().path) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: folder.appendingPathComponent("log.json"), options: .atomic)
    }

    struct MergeSummary { var sessions = 0, checkIns = 0, workouts = 0 }

    /// Merges another log.json into this one, typically the web app's from a phone (web/src/model/merge.ts merges the
    /// same way there). This log stays the base: its records keep their slots and its settings stay. The other log's
    /// weights move to the nearest of your bells, a session done in both becomes an extra session that day, a finished
    /// session replaces a skipped or missed one, the later check-in of a day wins, and each move's progression comes
    /// from whichever log changed it last.
    func importLog(from url: URL) throws -> MergeSummary {
        let other = try Self.decoder.decode(StoreFile.self, from: Data(contentsOf: url))
        var summary = MergeSummary()
        let theirs = other.settings?.equipment ?? Equipment()
        let ours = settings.equipment
        func remap(_ i: Int) -> Int {
            theirs == ours ? i : Kettlebell.index(nearestPounds: Kettlebell.pounds(i, in: theirs), in: ours)
        }
        func rank(_ s: SessionRecord.Status) -> Int { s == .done ? 2 : s == .skipped ? 1 : 0 }
        func nextExtra(_ day: String) -> Int {
            max(Self.extraSlotBase - 1, records.filter { $0.day == day }.map(\.slot).max() ?? 0) + 1
        }

        for r in other.records.sorted(by: { $0.at < $1.at }) {
            if records.contains(where: { $0.day == r.day && $0.at == r.at && $0.sessionID == r.sessionID && $0.status == r.status }) { continue }
            if r.slot >= Self.extraSlotBase {
                records.append(r.moved(to: nextExtra(r.day)))
                summary.sessions += 1
            } else if let i = records.firstIndex(where: { $0.day == r.day && $0.slot == r.slot }) {
                if records[i].status == .done && r.status == .done {
                    records.append(r.moved(to: nextExtra(r.day)))
                    summary.sessions += 1
                } else if rank(r.status) > rank(records[i].status) {
                    records[i] = r
                    summary.sessions += 1
                }
            } else {
                records.append(r)
                summary.sessions += 1
            }
        }
        records.sort { $0.at < $1.at }

        for c in other.checkIns ?? [] {
            if let i = checkIns.firstIndex(where: { $0.day == c.day }) {
                guard c.at > checkIns[i].at else { continue }
                checkIns[i] = c
            } else {
                checkIns.append(c)
            }
            summary.checkIns += 1
        }
        checkIns.sort { $0.day < $1.day }

        let theirHistory = (other.progressHistory ?? []).map { var e = $0; e.weightIndex = remap(e.weightIndex); return e }
        func lastChange(_ list: [ProgressEntry], _ id: String) -> Date { list.filter { $0.exerciseID == id }.map(\.date).max() ?? .distantPast }
        for (id, p) in other.progress where progress[id] == nil || lastChange(theirHistory, id) > lastChange(progressHistory, id) {
            var mine = p
            mine.weightIndex = remap(p.weightIndex)
            progress[id] = mine
        }
        for e in theirHistory where !progressHistory.contains(where: {
            $0.date == e.date && $0.exerciseID == e.exerciseID && $0.weightIndex == e.weightIndex && $0.reps == e.reps
        }) {
            progressHistory.append(e)
        }
        progressHistory.sort { $0.date < $1.date }

        for w in other.customWorkouts ?? [] where !customWorkouts.contains(where: { $0.id == w.id }) {
            var copy = w
            for i in copy.items.indices { copy.items[i].weightIndex = copy.items[i].weightIndex.map(remap) }
            customWorkouts.append(copy)
            summary.workouts += 1
        }

        startDate = min(startDate, other.startDate)
        save()
        HealthExport.sync(records)
        return summary
    }
}

private extension SessionRecord {
    func moved(to slot: Int) -> SessionRecord {
        SessionRecord(day: day, slot: slot, sessionID: sessionID, title: title, kind: kind, status: status, reason: reason,
                      rating: rating, feedback: feedback, swingReps: swingReps, minutes: minutes, items: items, at: at)
    }
}

extension Session {
    /// One line per exercise, e.g. "Kettlebell deadlift · 2 × 6 reps @ 17.9 lb".
    var itemLines: [String] {
        items.map { item in
            "\(item.exercise.name) · \(item.amountText)" + (item.weightIndex.map { " @ \(Kettlebell.label($0))" } ?? "")
        }
    }
}
