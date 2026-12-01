import AVFoundation
import Charts
import SwiftUI

/// The main window: today's plan, stats over time, settings, and the exercise library.
struct DashboardView: View {
    let store: Store
    let scheduler: Scheduler
    let startSlot: (Slot) -> Void
    let startWorkout: (Program.Workout) -> Void
    let startCustom: (CustomWorkout) -> Void
    let updateCheckIn: () -> Void
    @State private var tab: Tab

    /// `initialTab` picks the tab the window opens on (the Settings… menu item uses it); without it, `--tab N` or Today.
    init(store: Store, scheduler: Scheduler, startSlot: @escaping (Slot) -> Void, startWorkout: @escaping (Program.Workout) -> Void,
         startCustom: @escaping (CustomWorkout) -> Void, updateCheckIn: @escaping () -> Void, initialTab: Tab? = nil) {
        self.store = store
        self.scheduler = scheduler
        self.startSlot = startSlot
        self.startWorkout = startWorkout
        self.startCustom = startCustom
        self.updateCheckIn = updateCheckIn
        _tab = State(initialValue: initialTab ?? Self.debugTab ?? .today)
    }

    /// Debug: --tab N opens on that tab.
    private static var debugTab: Tab? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--tab"), i + 1 < a.count, let n = Int(a[i + 1]), Tab.allCases.indices.contains(n) else { return nil }
        return Tab.allCases[n]
    }

    enum Tab: String, CaseIterable {
        case today = "Today", progress = "Progress", history = "History", settings = "Plan & settings", library = "Exercises"
    }

    var body: some View {
        TabView(selection: $tab) {
            TodayTab(store: store, scheduler: scheduler, startSlot: startSlot, startWorkout: startWorkout, startCustom: startCustom, updateCheckIn: updateCheckIn)
                .tabItem { Text(Tab.today.rawValue) }.tag(Tab.today)
            ProgressTab(store: store)
                .tabItem { Text(Tab.progress.rawValue) }.tag(Tab.progress)
            HistoryTab(store: store, startSlot: startSlot)
                .tabItem { Text(Tab.history.rawValue) }.tag(Tab.history)
            SettingsTab(store: store)
                .tabItem { Text(Tab.settings.rawValue) }.tag(Tab.settings)
            LibraryView(store: store)
                .tabItem { Text(Tab.library.rawValue) }.tag(Tab.library)
        }
        .padding(.top, 8)
        .frame(minWidth: 1000, minHeight: 700)
    }
}

// MARK: Today

private struct TodayTab: View {
    let store: Store
    let scheduler: Scheduler
    let startSlot: (Slot) -> Void
    let startWorkout: (Program.Workout) -> Void
    let startCustom: (CustomWorkout) -> Void
    let updateCheckIn: () -> Void
    @State private var expanded: Set<Int> = []
    @State private var builderTarget: CustomWorkout?
    @State private var pendingDelete: CustomWorkout?

    var body: some View {
        let now = Date()
        let plan = store.plan(for: now)
        let day = Store.dayKey(now)
        let week = Program.programWeek(start: store.startDate, on: now)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(now.formatted(.dateTime.weekday(.wide).month().day())).font(.largeTitle.bold())
                        Text("Week \(week) · \(week <= Program.fundamentalsWeeks ? "Fundamentals" : "Swings unlocked")")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    let streak = store.streak(now: now)
                    Label(streak > 0 ? "\(streak) day streak" : "Start a streak today", systemImage: "flame.fill")
                        .font(.title3).foregroundStyle(streak > 0 ? Color.orange : Color.secondary)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(store.checkIn(for: now)?.summary ?? "No check-in yet today.")
                            Spacer()
                            Button(store.checkIn(for: now) == nil ? "Check in" : "Update check-in") { updateCheckIn() }
                        }
                        ForEach(plan.notes, id: \.self) { Text("• \($0)").foregroundStyle(.orange) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } label: { Text("How you're feeling") }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Start a workout now").font(.headline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                        ForEach(Program.workouts) { w in
                            Button { startWorkout(w) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(w.title).font(.headline)
                                        Spacer()
                                        Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(.orange)
                                    }
                                    Text(w.blurb).font(.callout).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(12)
                                .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Your workouts").font(.headline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                        ForEach(store.customWorkouts) { w in
                            let moves = w.items.filter { $0.exercise != nil }.count
                            VStack(alignment: .leading, spacing: 8) {
                                Text(w.name).font(.headline).lineLimit(1)
                                Text("\(moves) move\(moves == 1 ? "" : "s") · about \(w.estimatedMinutes) min")
                                    .font(.callout).foregroundStyle(.secondary)
                                HStack {
                                    Button { startCustom(w) } label: { Label("Start", systemImage: "play.fill") }
                                        .buttonStyle(.borderedProminent).tint(.orange)
                                        .disabled(moves == 0)
                                    Button("Edit") { builderTarget = w }
                                    Spacer()
                                    Button { pendingDelete = w } label: { Image(systemName: "trash") }
                                        .buttonStyle(.borderless)
                                        .help("Delete this workout")
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                            .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                        }
                        Button { builderTarget = CustomWorkout(name: "", items: []) } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(.orange)
                                Text("Build a workout").font(.headline)
                                Text("Pick moves, sets, reps and weight").font(.callout).foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 74)
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [5])))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("Today's sessions").font(.headline)
                if plan.slots.isEmpty {
                    Text("No sessions today. Change your training days in Plan & settings.").foregroundStyle(.secondary)
                }
                ForEach(plan.slots) { slot in
                    let record = store.record(day: day, slot: slot.index)
                    GroupBox {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                Text(slot.timeText).monospacedDigit().frame(width: 80, alignment: .leading).foregroundStyle(.secondary)
                                Text(slot.session.title).font(.headline)
                                Text(slot.session.kind.label).font(.caption).padding(.horizontal, 8).padding(.vertical, 2)
                                    .background(.quaternary, in: Capsule())
                                Spacer()
                                status(record)
                                Button(record == nil ? "Start now" : record?.status == .done ? "Redo" : "Do it now") { startSlot(slot) }
                                Button { toggle(slot.index) } label: {
                                    Image(systemName: expanded.contains(slot.index) ? "chevron.up" : "chevron.down")
                                }
                                .buttonStyle(.borderless)
                            }
                            if expanded.contains(slot.index) {
                                ForEach(slot.session.items) { item in
                                    HStack {
                                        Text(item.exercise.name)
                                        Spacer()
                                        Text(item.amountText).monospacedDigit().foregroundStyle(.secondary)
                                        if let w = item.weightIndex { Text("@ \(Kettlebell.label(w))").foregroundStyle(.orange) }
                                    }
                                    .padding(.leading, 92)
                                }
                                if let reason = record?.reason {
                                    Text("Skipped: \(reason)").foregroundStyle(.secondary).padding(.leading, 92)
                                }
                                if let rating = record?.rating {
                                    Text("Felt: \(rating.label)").foregroundStyle(.secondary).padding(.leading, 92)
                                }
                                ForEach(record?.feedback ?? [], id: \.exerciseID) { f in
                                    Text(f.summary).foregroundStyle(.secondary).padding(.leading, 92)
                                }
                            }
                        }
                    }
                }

                let extras = store.records.filter { $0.day == day && $0.slot >= Store.extraSlotBase }
                if !extras.isEmpty {
                    Text("Extra sessions today").font(.headline)
                    ForEach(extras) { r in HistoryRow(record: r) }
                }
            }
            .padding(24)
        }
        .onAppear { expanded = Set(plan.slots.filter { store.record(day: day, slot: $0.index) == nil }.prefix(1).map(\.index)) }
        .sheet(item: $builderTarget) { w in WorkoutBuilder(store: store, workout: w) }
        .confirmationDialog(
            "Delete \"\(pendingDelete?.name ?? "")\"?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { w in
            Button("Delete", role: .destructive) { store.deleteCustomWorkout(id: w.id) }
        } message: { _ in
            Text("This can't be undone.")
        }
    }

    private func toggle(_ i: Int) {
        if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
    }

    @ViewBuilder
    private func status(_ record: SessionRecord?) -> some View {
        switch record?.status {
        case .done: Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .skipped: Label("Skipped", systemImage: "forward.circle.fill").foregroundStyle(.orange)
        case .missed: Label("Missed", systemImage: "minus.circle").foregroundStyle(.secondary)
        case nil: EmptyView()
        }
    }
}

// MARK: Progress

private struct ProgressTab: View {
    let store: Store
    @State private var days = 28

    private struct DayCount: Identifiable {
        let date: Date
        let status: String
        let count: Int
        var id: String { "\(date)\(status)" }
    }

    var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let from = cal.date(byAdding: .day, value: -(days - 1), to: today)!
        let recent = store.records.filter { $0.at >= from }
        let totals = store.weekTotals()

        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 28) {
                    stat("\(store.streak())", "day streak")
                    stat("\(totals.sessions)", "sessions this week")
                    stat("\(totals.swings)", "swings this week")
                    stat("\(totals.minutes)", "minutes this week")
                    stat("\(recent.filter { $0.status == .done }.count)", "sessions in \(days) days")
                    Spacer()
                    Picker("", selection: $days) {
                        Text("2 weeks").tag(14); Text("4 weeks").tag(28); Text("12 weeks").tag(84)
                    }
                    .pickerStyle(.segmented).frame(width: 260)
                }

                chartBox("Current targets") { targetsTable }

                chartBox("Sessions per day") {
                    let counts = Dictionary(grouping: recent) { "\($0.day)|\($0.status.rawValue)" }
                        .compactMap { key, rs -> DayCount? in
                            let parts = key.split(separator: "|")
                            guard let d = rs.first.map({ cal.startOfDay(for: $0.at) }) else { return nil }
                            return DayCount(date: d, status: String(parts[1]), count: rs.count)
                        }
                    if Set(recent.map(\.day)).count < 2 {
                        ChartEmptyState(height: 200)
                    } else {
                        Chart(counts) {
                            BarMark(x: .value("Day", $0.date, unit: .day), y: .value("Sessions", $0.count))
                                .foregroundStyle(by: .value("Status", $0.status))
                        }
                        .chartForegroundStyleScale(["done": Color.green, "skipped": Color.orange, "missed": Color.secondary.opacity(0.5)])
                        .chartXScale(domain: from...cal.date(byAdding: .day, value: 1, to: today)!)
                        .frame(height: 200)
                    }
                }

                chartBox("Bell weight by exercise") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: 3), alignment: .leading, spacing: 18) {
                        ForEach(Library.all.filter { $0.kind == .bell }) { BellWeightChart(exercise: $0, store: store) }
                    }
                }

                chartBox("Pain from your check-ins") { painGrid }

                let skips = store.records.filter { $0.status == .skipped && $0.reason != nil }.suffix(8).reversed()
                if !skips.isEmpty {
                    chartBox("Recent skip reasons") {
                        ForEach(Array(skips)) { r in
                            HStack {
                                Text(r.day).monospacedDigit().foregroundStyle(.secondary)
                                Text(r.title)
                                Text("— \(r.reason ?? "")").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private var targetsTable: some View {
        Grid(alignment: .leading, horizontalSpacing: 36, verticalSpacing: 8) {
            GridRow {
                ForEach(["Move", "Weight", "Reps", "Last change"], id: \.self) {
                    Text($0).font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider()
            ForEach(Library.all.filter { $0.kind == .bell }) { e in
                let p = store.progress[e.id] ?? ExerciseProgress(for: e)
                let changed = store.progressHistory.last { $0.exerciseID == e.id }?.date
                GridRow {
                    Text(e.name)
                    Text(Kettlebell.label(p.weightIndex)).monospacedDigit().foregroundStyle(.orange)
                    Text(repsText(e, p.reps)).monospacedDigit()
                    Text(changed.map { $0.formatted(.dateTime.month(.abbreviated).day()) } ?? "Starting point").foregroundStyle(.secondary)
                }
            }
        }
    }

    private var painGrid: some View {
        let checkIns = Array(store.checkIns.suffix(21))
        let areas = PainArea.allCases.filter { a in checkIns.contains { $0.level(a) > 0 } }
        return Group {
            if checkIns.isEmpty || areas.isEmpty {
                Text(checkIns.isEmpty ? "No check-ins yet." : "No pain reported. Nice.").foregroundStyle(.secondary)
            } else {
                Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 4) {
                    GridRow {
                        Text("")
                        ForEach(checkIns, id: \.day) { Text(String($0.day.suffix(5))).font(.caption2).foregroundStyle(.secondary) }
                    }
                    ForEach(areas) { a in
                        GridRow {
                            Text(a.label).font(.callout)
                            ForEach(checkIns, id: \.day) { c in
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(BodyDiagram.colors[c.level(a)])
                                    .frame(width: 34, height: 18)
                                    .help("\(a.label) on \(c.day): \(CheckIn.levels[c.level(a)])")
                            }
                        }
                    }
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value).font(.title.bold().monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func chartBox<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        GroupBox {
            VStack(alignment: .leading) { content() }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
        } label: { Text(title).font(.headline) }
    }
}

/// One bell move's weight over time: a step line, or a note until there are at least two days of data.
private struct BellWeightChart: View {
    let exercise: Exercise
    let store: Store

    private struct Point: Identifiable {
        let id: Int
        let date: Date
        let lb: Double
    }

    private var points: [Point] {
        var raw = [(store.startDate, Kettlebell.startIndex(exercise.startWeight))]
        raw += store.progressHistory.filter { $0.exerciseID == exercise.id }.map { ($0.date, $0.weightIndex) }
        raw.append((Date(), store.progress[exercise.id]?.weightIndex ?? Kettlebell.startIndex(exercise.startWeight)))
        return raw.enumerated().map { Point(id: $0.offset, date: $0.element.0, lb: Kettlebell.weight($0.element.1)) }
    }

    var body: some View {
        let data = points
        let cal = Calendar.current
        let span = cal.dateComponents([.day], from: cal.startOfDay(for: data[0].date), to: cal.startOfDay(for: data[data.count - 1].date)).day ?? 0
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(exercise.name).font(.subheadline.bold())
                Spacer()
                Text(Kettlebell.label(store.progress[exercise.id]?.weightIndex ?? Kettlebell.startIndex(exercise.startWeight)))
                    .font(.caption).foregroundStyle(.orange)
            }
            if span < 1 {
                ChartEmptyState(height: 110)
            } else {
                Chart(data) {
                    LineMark(x: .value("Date", $0.date), y: .value(Kettlebell.unit.rawValue, $0.lb))
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(Color.orange)
                }
                .chartYScale(domain: 0...(Kettlebell.weight(Kettlebell.maxIndex) * 1.05))
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                .chartXScale(domain: data[0].date...data[data.count - 1].date)
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                .frame(height: 110)
            }
        }
    }
}

private struct ChartEmptyState: View {
    let height: CGFloat

    var body: some View {
        Text("Charts fill in after a few days of sessions")
            .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

/// "8 reps", or "30 s" for the suitcase march, which is timed.
private func repsText(_ exercise: Exercise, _ reps: Int) -> String {
    exercise.id == Library.suitcaseMarch.id ? "\(reps) s" : "\(reps) reps"
}

// MARK: Settings

private struct SettingsTab: View {
    let store: Store

    var body: some View {
        let s = store.settings
        Form {
            Section("Your kettlebells") {
                Picker("Type", selection: binding(\.equipment.kind)) {
                    ForEach(Equipment.Kind.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.radioGroup)
                if s.equipment.kind == .separate {
                    Picker("Unit", selection: Binding(
                        get: { store.settings.equipment.unit },
                        set: { unit in store.updateSettings { $0.equipment.convert(to: unit) } }
                    )) {
                        ForEach(Equipment.Unit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                    BellPicker(store: store)
                }
                Text(s.equipment.kind == .adjustable
                     ? "Sessions tell you which plates to keep on the bell."
                     : s.equipment.bells.isEmpty
                        ? "Pick at least one bell. Until then the app uses the adjustable bell's weights."
                        : "Sessions tell you which bell to pick up, and progression steps up to your next heavier bell. Weights you've reached move to the nearest bell you have.")
                    .foregroundStyle(.secondary)
            }

            Section("Reminders") {
                Picker("When a session is due", selection: binding(\.reminderStyle)) {
                    ForEach(ReminderStyle.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.radioGroup)
                if s.reminderStyle == .notifyThenWindow {
                    Stepper("Open the session window after \(s.graceMinutes) min if you don't respond",
                            value: binding(\.graceMinutes), in: 1...30)
                }
                if s.reminderStyle != .window && !Notifier.shared.usable {
                    Text("Notifications are off for Kettlebell Buddy, so sessions open their window instead. Turn them on in System Settings › Notifications.")
                        .foregroundStyle(.orange)
                }
                PauseControls(store: store)
            }

            Section("Schedule") {
                Picker("Reminders", selection: binding(\.scheduleMode)) {
                    ForEach(ScheduleMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: 280)
                if s.scheduleMode == .repeating {
                    Picker("Every", selection: binding(\.intervalMinutes)) {
                        ForEach(Settings.intervals, id: \.self) { Text(Self.duration($0)).tag($0) }
                    }
                    Picker("From", selection: binding(\.startMinute)) {
                        ForEach(Array(stride(from: 5 * 60, to: 23 * 60, by: 30)), id: \.self) { Text(Settings.timeText($0)).tag($0) }
                    }
                    Picker("Until", selection: binding(\.endMinute)) {
                        ForEach(Array(stride(from: s.startMinute + 30, through: 24 * 60 - 30, by: 30)), id: \.self) { Text(Settings.timeText($0)).tag($0) }
                    }
                } else {
                    ExactTimesEditor(store: store)
                }
                Text(s.slotsPerDay == 0
                     ? "No reminders: add a time."
                     : "\(s.slotsPerDay) session\(s.slotsPerDay == 1 ? "" : "s") a day: \(s.slotTimes.map(Settings.timeText).joined(separator: ", ")).")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text("Training days")
                    Spacer()
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { d in
                        Toggle(Settings.weekdayNames[d - 1], isOn: Binding(
                            get: { store.settings.trainingDays.contains(d) },
                            set: { on in store.updateSettings { if on { $0.trainingDays.insert(d) } else { $0.trainingDays.remove(d) } } }
                        ))
                        .toggleStyle(.button)
                    }
                }
                Picker("Mobility-only day", selection: binding(\.mobilityOnlyWeekday)) {
                    Text("None").tag(0)
                    ForEach(1...7, id: \.self) { Text(Settings.weekdayNames[$0 - 1]).tag($0) }
                }
            }

            Section("Voice") {
                Toggle("Spoken cues during sessions", isOn: binding(\.voiceEnabled))
                Picker("Voice", selection: Binding(
                    get: { store.settings.voiceID ?? "" },
                    set: { id in store.updateSettings { $0.voiceID = id.isEmpty ? nil : id } }
                )) {
                    Text("Automatic").tag("")
                    Text("System voice (use Siri voices)").tag(Speech.systemVoiceID)
                    ForEach(Speech.englishVoices, id: \.identifier) { Text(Speech.label($0)).tag($0.identifier) }
                }
                HStack {
                    Button("Test voice") { Speech.shared.say("Snap your hips forward and squeeze your glutes. Rest 45 seconds.", force: true) }
                    Spacer()
                    Button("Open Spoken Content settings…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent")!)
                    }
                }
                Text("Easiest natural voice: in Spoken Content, set System voice to one of the Siri voices at the top of its list, then pick \"System voice\" here. Automatic uses a Premium or Enhanced voice if you've downloaded one, otherwise the system voice.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                ForEach(Library.all) { e in
                    HStack(spacing: 12) {
                        Toggle(e.name, isOn: Binding(
                            get: { !store.settings.excluded.contains(e.id) },
                            set: { on in store.updateSettings { if on { $0.excluded.remove(e.id) } else { $0.excluded.insert(e.id) } } }
                        ))
                        .labelsHidden()
                        Text(e.name)
                        Spacer()
                        if e.kind == .bell {
                            let p = store.progress[e.id] ?? ExerciseProgress(for: e)
                            Picker("Weight", selection: Binding(
                                get: { p.weightIndex },
                                set: { store.setProgress(e.id, weightIndex: $0, reps: p.reps) }
                            )) {
                                ForEach(Kettlebell.settings.indices, id: \.self) { Text(Kettlebell.label($0)).tag($0) }
                            }
                            .labelsHidden()
                            .frame(width: 110)
                            Stepper(repsText(e, p.reps), onIncrement: {
                                store.setProgress(e.id, weightIndex: p.weightIndex, reps: p.reps + e.repStep)
                            }, onDecrement: {
                                store.setProgress(e.id, weightIndex: p.weightIndex, reps: p.reps - e.repStep)
                            })
                            .frame(width: 130)
                        }
                    }
                }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exercises")
                    Text("Turn moves off to keep them out of every session. Bell moves: set the weight and reps you're at. Progression carries on from there.")
                        .font(.caption).foregroundStyle(.secondary).textCase(nil)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func binding<T>(_ key: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { store.settings[keyPath: key] }, set: { v in store.updateSettings { $0[keyPath: key] = v } })
    }

    /// "45 min", "1 h", "1.5 h".
    static func duration(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let h = Double(minutes) / 60
        return h == h.rounded() ? "\(Int(h)) h" : String(format: "%.1f h", h)
    }
}
