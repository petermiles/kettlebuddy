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
        VStack(spacing: 0) {
            tabBar
            Rectangle().fill(Theme.hair).frame(height: 1)
            switch tab {
            case .today:
                TodayTab(store: store, scheduler: scheduler, startSlot: startSlot, startWorkout: startWorkout, startCustom: startCustom, updateCheckIn: updateCheckIn)
            case .progress:
                ProgressTab(store: store)
            case .history:
                HistoryTab(store: store, startSlot: startSlot)
            case .settings:
                SettingsTab(store: store)
            case .library:
                LibraryView(store: store)
            }
        }
        .frame(minWidth: 1000, minHeight: 700)
        .themeGround()
        .preferredColorScheme(.light)
    }

    /// The sections as a row of keys: the open one is the dark key, the rest are light.
    private var tabBar: some View {
        HStack(spacing: 10) {
            ForEach(Tab.allCases, id: \.self) { t in
                let on = tab == t
                Button { tab = t } label: {
                    Text(t.rawValue).font(Theme.font(15, .medium)).textCase(.lowercase).fixedSize().padding(.horizontal, -2)
                }
                .buttonStyle(.dashKey(on ? .ink : .plain, minHeight: 38))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer()
        }
        .padding(.horizontal, 28).padding(.top, 16).padding(.bottom, 14)
    }
}

// MARK: Shared pieces

/// A lowercase, light section heading.
struct DashHeading: View {
    let text: String
    var size: CGFloat

    init(_ text: String, size: CGFloat = 24) {
        self.text = text
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(Theme.font(size, .light))
            .textCase(.lowercase)
            .foregroundStyle(Theme.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A small outlined tag ("Strength", "Extra", a level).
struct DashTag: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.capsFont(11))
            .textCase(.uppercase)
            .tracking(0.5)
            .foregroundStyle(Theme.soft)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(Theme.hair, lineWidth: 1))
    }
}

/// Done / Skipped / Missed with an icon and a word, in ink and grey (never colour alone).
struct DashStatus: View {
    let status: SessionRecord.Status

    var body: some View {
        Group {
            switch status {
            case .done: Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.ink)
            case .skipped: Label("Skipped", systemImage: "forward.circle.fill").foregroundStyle(Theme.soft)
            case .missed: Label("Missed", systemImage: "minus.circle").foregroundStyle(Theme.soft)
            }
        }
        .font(Theme.capsFont(12))
        .textCase(.uppercase)
        .tracking(0.5)
    }
}

/// The text of a compact key: lowercase, 15 pt.
struct DashKeyLabel: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title).font(Theme.font(15, .medium)).textCase(.lowercase).fixedSize().padding(.horizontal, -4)
    }
}

/// The glyph of a compact key with no text.
struct DashKeyIcon: View {
    let name: String

    init(_ name: String) { self.name = name }

    var body: some View {
        Image(systemName: name).font(Theme.font(14, .medium)).padding(.horizontal, -10)
    }
}

extension ButtonStyle where Self == KeyStyle {
    /// A smaller key for rows and toolbars.
    static func dashKey(_ tone: KeyStyle.Tone = .plain, minHeight: CGFloat = 34) -> KeyStyle {
        KeyStyle(tone: tone, radius: 10, minWidth: minHeight, minHeight: minHeight)
    }
}

/// A Toggle drawn as a key: dark when on, light when off.
struct DashKeyToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label.font(Theme.font(15, .medium)).textCase(.lowercase).padding(.horizontal, -4)
        }
        .buttonStyle(.dashKey(configuration.isOn ? .ink : .plain))
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

private extension View {
    /// Chart axes in hairline grid and soft labels.
    func themedChartAxes(x: AxisMarkValues = .automatic, y: AxisMarkValues = .automatic) -> some View {
        self
            .chartXAxis {
                AxisMarks(values: x) { _ in
                    AxisGridLine().foregroundStyle(Theme.hair)
                    AxisValueLabel().foregroundStyle(Theme.soft)
                }
            }
            .chartYAxis {
                AxisMarks(values: y) { _ in
                    AxisGridLine().foregroundStyle(Theme.hair)
                    AxisValueLabel().foregroundStyle(Theme.soft)
                }
            }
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
        // The first session not yet done today is the one to press.
        let nextOpen = plan.slots.first { store.record(day: day, slot: $0.index) == nil }?.index
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(now.formatted(.dateTime.weekday(.wide).month().day()))
                            .font(Theme.font(40, .light)).textCase(.lowercase)
                            .accessibilityAddTraits(.isHeader)
                        Caps("Week \(week) · \(week <= Program.fundamentalsWeeks ? "Fundamentals" : "Swings unlocked")")
                    }
                    Spacer()
                    streakPanel(store.streak(now: now))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Caps("How you're feeling")
                    HStack {
                        Text(store.checkIn(for: now)?.summary ?? "No check-in yet today.")
                        Spacer()
                        Button { updateCheckIn() } label: { DashKeyLabel(store.checkIn(for: now) == nil ? "Check in" : "Update check-in") }
                            .buttonStyle(.dashKey())
                    }
                    ForEach(plan.notes, id: \.self) { Text("• \($0)").font(Theme.font(15, .medium)) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                VStack(alignment: .leading, spacing: 12) {
                    DashHeading("Start a workout now")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                        ForEach(Program.workouts) { w in
                            Button { startWorkout(w) } label: {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(w.title).font(Theme.font(17, .medium))
                                        Text(w.blurb).font(Theme.font(14)).foregroundStyle(Theme.soft)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 8)
                                    Image(systemName: "play.fill").font(Theme.font(14)).padding(.top, 4)
                                }
                                .padding(.vertical, 12)
                                .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                            }
                            .buttonStyle(KeyStyle(tone: .plain, radius: 14, minHeight: 104))
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    DashHeading("Your workouts")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                        ForEach(store.customWorkouts) { w in
                            let moves = w.items.filter { $0.exercise != nil }.count
                            VStack(alignment: .leading, spacing: 10) {
                                Text(w.name).font(Theme.font(17, .medium)).lineLimit(1)
                                Caps("\(moves) move\(moves == 1 ? "" : "s") · about \(w.estimatedMinutes) min")
                                HStack {
                                    Button { startCustom(w) } label: {
                                        Label("Start", systemImage: "play.fill").font(Theme.font(15, .medium)).textCase(.lowercase)
                                    }
                                    .buttonStyle(.dashKey())
                                    .disabled(moves == 0)
                                    Button { builderTarget = w } label: { DashKeyLabel("Edit") }
                                        .buttonStyle(.dashKey())
                                    Spacer()
                                    Button { pendingDelete = w } label: {
                                        Image(systemName: "trash").foregroundStyle(Theme.soft).padding(6)
                                    }
                                    .buttonStyle(.plain)
                                    .help("Delete this workout")
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
                            .card(padding: 16, radius: 14)
                        }
                        Button { builderTarget = CustomWorkout(name: "", items: []) } label: {
                            VStack(spacing: 4) {
                                Image(systemName: "plus.circle.fill").font(Theme.font(22))
                                Text("Build a workout").font(Theme.font(17, .medium)).textCase(.lowercase)
                                Text("Pick moves, sets, reps and weight").font(Theme.font(14)).foregroundStyle(Theme.soft)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, minHeight: 74)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(Theme.soft.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [5]))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    DashHeading("Today's sessions")
                    if plan.slots.isEmpty {
                        Text("No sessions today. Change your training days in Plan & settings.").foregroundStyle(Theme.soft)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(plan.slots.enumerated()), id: \.element.id) { n, slot in
                                if n > 0 { Rectangle().fill(Theme.hair).frame(height: 1) }
                                sessionRow(slot, record: store.record(day: day, slot: slot.index), isNext: slot.index == nextOpen)
                            }
                        }
                        .card(padding: 0)
                    }
                }

                let extras = store.records.filter { $0.day == day && $0.slot >= Store.extraSlotBase }
                if !extras.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        DashHeading("Extra sessions today")
                        ForEach(extras) { r in HistoryRow(record: r) }
                    }
                }
            }
            .padding(28)
        }
        .font(Theme.font(15))
        .onAppear {
            expanded = Set(plan.slots.filter { store.record(day: day, slot: $0.index) == nil }.prefix(1).map(\.index))
            // Debug: --builder opens the workout builder on two moves. Nothing is saved unless you press Save.
            if CommandLine.arguments.contains("--builder") {
                builderTarget = CustomWorkout(name: "Desk circuit", items: Library.all.prefix(3).map { CustomItem($0, progress: store.progress) })
            }
        }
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

    /// The streak on a small display: the flame is lit while there is a streak.
    private func streakPanel(_ streak: Int) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "flame.fill").foregroundStyle(streak > 0 ? Theme.signal : Theme.screenSoft).accessibilityHidden(true)
            Text(streak > 0 ? "\(streak) day streak" : "Start a streak today")
                .font(Theme.font(17, .medium).monospacedDigit())
        }
        .accessibilityElement(children: .combine)
        .displayPanel(padding: 14, radius: 12)
    }

    private func sessionRow(_ slot: Slot, record: SessionRecord?, isNext: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Text(slot.timeText).font(Theme.font(17, .medium).monospacedDigit())
                    .frame(width: 84, alignment: .leading)
                Text(slot.session.title).font(Theme.font(17, .medium))
                DashTag(slot.session.kind.label)
                Spacer()
                if let record { DashStatus(status: record.status) }
                Button { startSlot(slot) } label: {
                    DashKeyLabel(record == nil ? "Start now" : record?.status == .done ? "Redo" : "Do it now")
                }
                .buttonStyle(.dashKey(isNext ? .signal : .plain))
                Button { toggle(slot.index) } label: { DashKeyIcon(expanded.contains(slot.index) ? "chevron.up" : "chevron.down") }
                    .buttonStyle(.dashKey())
                    .accessibilityLabel(expanded.contains(slot.index) ? "Hide details" : "Show details")
            }
            if expanded.contains(slot.index) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(slot.session.items) { item in
                        HStack {
                            Text(item.exercise.name)
                            Spacer()
                            Text(item.amountText).monospacedDigit().foregroundStyle(Theme.soft)
                            if let w = item.weightIndex { Text("@ \(Kettlebell.label(w))").font(Theme.font(15, .medium)) }
                        }
                    }
                    if let reason = record?.reason {
                        Text("Skipped: \(reason)").foregroundStyle(Theme.soft)
                    }
                    if let rating = record?.rating {
                        Text("Felt: \(rating.label)").foregroundStyle(Theme.soft)
                    }
                    ForEach(record?.feedback ?? [], id: \.exerciseID) { f in
                        Text(f.summary).foregroundStyle(Theme.soft)
                    }
                }
                .padding(.leading, 98)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
    }

    private func toggle(_ i: Int) {
        if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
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
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    DashHeading("Progress", size: 34)
                    Spacer()
                    Picker("", selection: $days) {
                        Text("2 weeks").tag(14); Text("4 weeks").tag(28); Text("12 weeks").tag(84)
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 260).tint(Theme.ink)
                }

                HStack(alignment: .top, spacing: 0) {
                    stat("\(store.streak())", "day streak")
                    Spacer(minLength: 16)
                    stat("\(totals.sessions)", "sessions this week")
                    Spacer(minLength: 16)
                    stat("\(totals.swings)", "swings this week")
                    Spacer(minLength: 16)
                    stat("\(totals.minutes)", "minutes this week")
                    Spacer(minLength: 16)
                    stat("\(recent.filter { $0.status == .done }.count)", "sessions in \(days) days")
                }
                .displayPanel(padding: 24, radius: 16)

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
                        .chartForegroundStyleScale(["done": Theme.ink, "skipped": Theme.signal, "missed": Theme.hair])
                        .chartXScale(domain: from...cal.date(byAdding: .day, value: 1, to: today)!)
                        .themedChartAxes()
                        .frame(height: 200)
                    }
                }

                chartBox("Bell weight by exercise") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 20, alignment: .top), count: 3), alignment: .leading, spacing: 22) {
                        ForEach(Library.all.filter { $0.kind == .bell }) { BellWeightChart(exercise: $0, store: store) }
                    }
                }

                chartBox("Pain from your check-ins") { painGrid }

                let skips = store.records.filter { $0.status == .skipped && $0.reason != nil }.suffix(8).reversed()
                if !skips.isEmpty {
                    chartBox("Recent skip reasons") {
                        ForEach(Array(skips)) { r in
                            HStack {
                                Text(r.day).monospacedDigit().foregroundStyle(Theme.soft)
                                Text(r.title)
                                Text("— \(r.reason ?? "")").foregroundStyle(Theme.soft)
                            }
                        }
                    }
                }
            }
            .padding(28)
        }
        .font(Theme.font(15))
    }

    private var targetsTable: some View {
        Grid(alignment: .leading, horizontalSpacing: 36, verticalSpacing: 8) {
            GridRow {
                ForEach(["Move", "Weight", "Reps", "Last change"], id: \.self) { Caps($0, size: 11) }
            }
            Rectangle().fill(Theme.hair).frame(height: 1).gridCellColumns(4)
            ForEach(Library.all.filter { $0.kind == .bell }) { e in
                let p = store.progress[e.id] ?? ExerciseProgress(for: e)
                let changed = store.progressHistory.last { $0.exerciseID == e.id }?.date
                GridRow {
                    Text(e.name)
                    Text(Kettlebell.label(p.weightIndex)).font(Theme.font(15, .medium).monospacedDigit())
                    Text(repsText(e, p.reps)).monospacedDigit()
                    Text(changed.map { $0.formatted(.dateTime.month(.abbreviated).day()) } ?? "Starting point").foregroundStyle(Theme.soft)
                }
            }
        }
    }

    private var painGrid: some View {
        let checkIns = Array(store.checkIns.suffix(21))
        let areas = PainArea.allCases.filter { a in checkIns.contains { $0.level(a) > 0 } }
        return Group {
            if checkIns.isEmpty || areas.isEmpty {
                Text(checkIns.isEmpty ? "No check-ins yet." : "No pain reported. Nice.").foregroundStyle(Theme.soft)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 4) {
                        GridRow {
                            Text("")
                            ForEach(checkIns, id: \.day) { Text(String($0.day.suffix(5))).font(Theme.font(10)).foregroundStyle(Theme.soft) }
                        }
                        ForEach(areas) { a in
                            GridRow {
                                Text(a.label).font(Theme.font(14))
                                ForEach(checkIns, id: \.day) { c in
                                    let level = c.level(a)
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 4).fill(BodyDiagram.colors[level])
                                        // The level as a digit too, so it never rests on colour alone.
                                        if level > 0 {
                                            Text("\(level)").font(Theme.font(11, .medium)).foregroundStyle(level == 3 ? Color.white : Theme.ink)
                                        }
                                    }
                                    .frame(width: 34, height: 20)
                                    .help("\(a.label) on \(c.day): \(CheckIn.levels[level])")
                                }
                            }
                        }
                    }
                    Caps((1...3).map { "\($0) \(CheckIn.levels[$0].lowercased())" }.joined(separator: " · "), size: 11)
                }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value).font(Theme.font(44, .light).monospacedDigit()).foregroundStyle(Theme.screenText)
            Caps(label, size: 11, color: Theme.screenSoft)
        }
        .accessibilityElement(children: .combine)
    }

    private func chartBox<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DashHeading(title, size: 20)
            VStack(alignment: .leading) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: 18)
        }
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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(exercise.name).font(Theme.font(15, .medium))
                Spacer()
                Text(Kettlebell.label(store.progress[exercise.id]?.weightIndex ?? Kettlebell.startIndex(exercise.startWeight)))
                    .font(Theme.font(13, .medium).monospacedDigit())
            }
            if span < 1 {
                ChartEmptyState(height: 110)
            } else {
                Chart(data) {
                    LineMark(x: .value("Date", $0.date), y: .value(Kettlebell.unit.rawValue, $0.lb))
                        .interpolationMethod(.stepEnd)
                        .foregroundStyle(Theme.ink)
                }
                .chartYScale(domain: 0...(Kettlebell.weight(Kettlebell.maxIndex) * 1.05))
                .chartXScale(domain: data[0].date...data[data.count - 1].date)
                .themedChartAxes(x: .automatic(desiredCount: 3), y: .automatic(desiredCount: 3))
                .frame(height: 110)
            }
        }
    }
}

private struct ChartEmptyState: View {
    let height: CGFloat

    var body: some View {
        Text("Charts fill in after a few days of sessions")
            .font(Theme.font(14)).foregroundStyle(Theme.soft).multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Theme.ground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                group("Your kettlebells") {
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
                        .foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                }

                group("Reminders") {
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
                            .font(Theme.font(15, .medium)).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 520, alignment: .leading)
                    }
                    PauseControls(store: store)
                }

                group("Schedule") {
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
                        .foregroundStyle(Theme.soft)
                        .fixedSize(horizontal: false, vertical: true)
                    LabeledContent("Training days") {
                        HStack(spacing: 6) {
                            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { d in
                                Toggle(Settings.weekdayNames[d - 1], isOn: Binding(
                                    get: { store.settings.trainingDays.contains(d) },
                                    set: { on in store.updateSettings { if on { $0.trainingDays.insert(d) } else { $0.trainingDays.remove(d) } } }
                                ))
                                .toggleStyle(DashKeyToggleStyle())
                            }
                        }
                    }
                    Picker("Mobility-only day", selection: binding(\.mobilityOnlyWeekday)) {
                        Text("None").tag(0)
                        ForEach(1...7, id: \.self) { Text(Settings.weekdayNames[$0 - 1]).tag($0) }
                    }
                }

                group("Voice") {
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
                        Button { Speech.shared.say("Snap your hips forward and squeeze your glutes. Rest 45 seconds.", force: true) } label: { DashKeyLabel("Test voice") }
                            .buttonStyle(.dashKey())
                        Spacer()
                        Button {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent")!)
                        } label: { DashKeyLabel("Open Spoken Content settings…") }
                            .buttonStyle(.dashKey())
                    }
                    Text("Easiest natural voice: in Spoken Content, set System voice to one of the Siri voices at the top of its list, then pick \"System voice\" here. Automatic uses a Premium or Enhanced voice if you've downloaded one, otherwise the system voice.")
                        .font(Theme.font(13)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    DashHeading("Exercises", size: 20)
                    Text("Turn moves off to keep them out of every session. Bell moves: set the weight and reps you're at. Progression carries on from there.")
                        .font(Theme.font(13)).foregroundStyle(Theme.soft)
                    VStack(spacing: 0) {
                        ForEach(Array(Library.all.enumerated()), id: \.element.id) { n, e in
                            if n > 0 { Rectangle().fill(Theme.hair).frame(height: 1) }
                            exerciseRow(e)
                        }
                    }
                    .card(padding: 0)
                }
            }
            .frame(maxWidth: 1000, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(Theme.font(15))
        .tint(Theme.ink)
    }

    /// A lowercase heading over a card of settings laid out as label and control.
    private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            DashHeading(title, size: 20)
            Form { content() }
                .formStyle(.columns)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
        }
    }

    private func exerciseRow(_ e: Exercise) -> some View {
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
        .padding(.horizontal, 16).padding(.vertical, 8)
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
