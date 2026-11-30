import AVFoundation
import Charts
import SwiftUI

/// The main window: today's plan, stats over time, settings, and the exercise library.
struct DashboardView: View {
    let store: Store
    let scheduler: Scheduler
    let startSlot: (Slot) -> Void
    let updateCheckIn: () -> Void
    // Debug: --tab N opens on that tab.
    @State private var tab: Tab = {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--tab"), i + 1 < a.count, let n = Int(a[i + 1]), Tab.allCases.indices.contains(n) else { return .today }
        return Tab.allCases[n]
    }()

    enum Tab: String, CaseIterable { case today = "Today", progress = "Progress", settings = "Plan & settings", library = "Exercises" }

    var body: some View {
        TabView(selection: $tab) {
            TodayTab(store: store, scheduler: scheduler, startSlot: startSlot, updateCheckIn: updateCheckIn)
                .tabItem { Text(Tab.today.rawValue) }.tag(Tab.today)
            ProgressTab(store: store)
                .tabItem { Text(Tab.progress.rawValue) }.tag(Tab.progress)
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
    let updateCheckIn: () -> Void
    @State private var expanded: Set<Int> = []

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
                    Label("\(store.streak(now: now)) day streak", systemImage: "flame.fill").font(.title3).foregroundStyle(.orange)
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(store.checkIn(for: now)?.summary ?? "No check-in yet today.")
                            Spacer()
                            Button(store.checkIn(for: now) == nil ? "Check in" : "Update check-in") { updateCheckIn() }
                                .disabled(scheduler.overlayVisible)
                        }
                        ForEach(plan.notes, id: \.self) { Text("• \($0)").foregroundStyle(.orange) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } label: { Text("How you're feeling") }

                if plan.slots.isEmpty {
                    Text("No snacks today. Change your training days in Plan & settings.").foregroundStyle(.secondary)
                }
                ForEach(plan.slots) { slot in
                    let record = store.record(day: day, slot: slot.index)
                    GroupBox {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                Text(slot.timeText).monospacedDigit().frame(width: 80, alignment: .leading).foregroundStyle(.secondary)
                                Text(slot.snack.title).font(.headline)
                                Text(slot.snack.kind.label).font(.caption).padding(.horizontal, 8).padding(.vertical, 2)
                                    .background(.quaternary, in: Capsule())
                                Spacer()
                                status(record)
                                if record == nil {
                                    Button("Start now") { startSlot(slot) }.disabled(scheduler.overlayVisible)
                                }
                                Button { toggle(slot.index) } label: {
                                    Image(systemName: expanded.contains(slot.index) ? "chevron.up" : "chevron.down")
                                }
                                .buttonStyle(.borderless)
                            }
                            if expanded.contains(slot.index) {
                                ForEach(slot.snack.items) { item in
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
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .onAppear { expanded = Set(plan.slots.filter { store.record(day: day, slot: $0.index) == nil }.prefix(1).map(\.index)) }
    }

    private func toggle(_ i: Int) {
        if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
    }

    @ViewBuilder
    private func status(_ record: SnackRecord?) -> some View {
        switch record?.status {
        case .done: Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .skipped: Label("Skipped", systemImage: "forward.circle.fill").foregroundStyle(.orange)
        case .missed: Label("Missed", systemImage: "xmark.circle").foregroundStyle(.red)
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
                    stat("\(totals.snacks)", "snacks this week")
                    stat("\(totals.swings)", "swings this week")
                    stat("\(totals.minutes)", "minutes this week")
                    stat("\(recent.filter { $0.status == .done }.count)", "snacks in \(days) days")
                    Spacer()
                    Picker("", selection: $days) {
                        Text("2 weeks").tag(14); Text("4 weeks").tag(28); Text("12 weeks").tag(84)
                    }
                    .pickerStyle(.segmented).frame(width: 260)
                }

                chartBox("Snacks per day") {
                    let counts = Dictionary(grouping: recent) { "\($0.day)|\($0.status.rawValue)" }
                        .compactMap { key, rs -> DayCount? in
                            let parts = key.split(separator: "|")
                            guard let d = rs.first.map({ cal.startOfDay(for: $0.at) }) else { return nil }
                            return DayCount(date: d, status: String(parts[1]), count: rs.count)
                        }
                    Chart(counts) {
                        BarMark(x: .value("Day", $0.date, unit: .day), y: .value("Snacks", $0.count))
                            .foregroundStyle(by: .value("Status", $0.status))
                    }
                    .chartForegroundStyleScale(["done": Color.green, "skipped": Color.orange, "missed": Color.red.opacity(0.6)])
                    .chartXScale(domain: from...cal.date(byAdding: .day, value: 1, to: today)!)
                    .frame(height: 200)
                }

                chartBox("Bell weight by exercise") {
                    let bell = Library.all.filter { $0.kind == .bell }
                    let points = bell.flatMap { e -> [(String, Date, Double)] in
                        var pts = [(e.name, store.startDate, Kettlebell.weight(e.startWeight))]
                        pts += store.progressHistory.filter { $0.exerciseID == e.id }.map { (e.name, $0.date, Kettlebell.weight($0.weightIndex)) }
                        let now = store.progress[e.id]?.weightIndex ?? e.startWeight
                        pts.append((e.name, Date(), Kettlebell.weight(now)))
                        return pts
                    }
                    Chart(points.indices, id: \.self) { i in
                        LineMark(x: .value("Date", points[i].1), y: .value("lb", points[i].2))
                            .foregroundStyle(by: .value("Exercise", points[i].0))
                            .interpolationMethod(.stepEnd)
                    }
                    .chartYScale(domain: 0...42)
                    .chartXScale(domain: store.startDate...max(Date(), cal.date(byAdding: .day, value: 14, to: store.startDate)!))
                    .frame(height: 200)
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

// MARK: Settings

private struct SettingsTab: View {
    let store: Store

    var body: some View {
        let s = store.settings
        Form {
            Section("Schedule") {
                Picker("First snack", selection: binding(\.startHour)) {
                    ForEach(5..<20) { Text(Settings.hourText($0)).tag($0) }
                }
                Picker("Day ends", selection: binding(\.endHour)) {
                    ForEach((s.startHour + 1)...22, id: \.self) { Text(Settings.hourText($0)).tag($0) }
                }
                Text("\(s.slotsPerDay) snacks a day, one every hour.").foregroundStyle(.secondary)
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
                Toggle("Spoken cues during snacks", isOn: binding(\.voiceEnabled))
                Picker("Voice", selection: Binding(
                    get: { store.settings.voiceID ?? "" },
                    set: { id in store.updateSettings { $0.voiceID = id.isEmpty ? nil : id } }
                )) {
                    Text("Best installed voice").tag("")
                    ForEach(Speech.englishVoices, id: \.identifier) { Text(Speech.label($0)).tag($0.identifier) }
                }
                HStack {
                    Button("Test voice") { Speech.shared.say("Snap your hips forward and squeeze your glutes. Rest 45 seconds.", force: true) }
                    if !Speech.hasNaturalVoice {
                        Text("Only basic voices are installed.").foregroundStyle(.orange)
                    }
                    Spacer()
                    Button("Download a natural voice…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent")!)
                    }
                }
                Text("In Spoken Content, open System voice › Manage Voices, pick English and download a Premium voice (for example Ava or Zoe). Then choose it here, or leave \"Best installed voice\".")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Exercises") {
                Text("Turn moves off to keep them out of every snack. Bell moves: set the weight and reps you're at. Progression carries on from there.")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(Library.all) { e in
                    HStack {
                        Toggle(e.name, isOn: Binding(
                            get: { !store.settings.excluded.contains(e.id) },
                            set: { on in store.updateSettings { if on { $0.excluded.remove(e.id) } else { $0.excluded.insert(e.id) } } }
                        ))
                        Spacer()
                        if e.kind == .bell {
                            let p = store.progress[e.id] ?? ExerciseProgress(for: e)
                            Stepper("\(Kettlebell.label(p.weightIndex))", onIncrement: {
                                store.setProgress(e.id, weightIndex: p.weightIndex + 1, reps: p.reps)
                            }, onDecrement: {
                                store.setProgress(e.id, weightIndex: p.weightIndex - 1, reps: p.reps)
                            })
                            .frame(width: 140)
                            Stepper("\(p.reps) \(e.id == Library.suitcaseMarch.id ? "s" : "reps")", onIncrement: {
                                store.setProgress(e.id, weightIndex: p.weightIndex, reps: p.reps + e.repStep)
                            }, onDecrement: {
                                store.setProgress(e.id, weightIndex: p.weightIndex, reps: p.reps - e.repStep)
                            })
                            .frame(width: 130)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func binding<T>(_ key: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { store.settings[keyPath: key] }, set: { v in store.updateSettings { $0[keyPath: key] = v } })
    }
}
