import SwiftUI

struct MenuView: View {
    let store: Store
    let scheduler: Scheduler
    let updateCheckIn: () -> Void
    let restore: () -> Void
    let openDashboard: () -> Void
    let startWorkout: (Program.Workout) -> Void

    var body: some View {
        let now = Date()
        let slots = store.slots(for: now)
        let day = Store.dayKey(now)
        let week = store.weekTotals(now: now)
        let programWeek = Program.programWeek(start: store.startDate, on: now)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kettlebell Buddy").font(.headline)
                    Text("Week \(programWeek) · \(programWeek <= Program.fundamentalsWeeks ? "Fundamentals" : "Swings unlocked")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                let streak = store.streak(now: now)
                Label(streak > 0 ? "\(streak) day streak" : "Start a streak today", systemImage: "flame.fill")
                    .foregroundStyle(streak > 0 ? Color.orange : Color.secondary)
            }

            if !slots.isEmpty { nextSession(scheduler.nextOpenSlot(now: now), now: now) }

            if Program.isTrainingDay(now) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Check-in").font(.subheadline.bold())
                        Spacer()
                        Button(store.checkIn(for: now) == nil ? "Check in now" : "Update") { updateCheckIn() }
                            .disabled(scheduler.overlayVisible)
                    }
                    Text(store.checkIn(for: now)?.summary ?? "Not yet. It opens with your first session.")
                        .font(.callout).foregroundStyle(.secondary)
                    ForEach(store.plan(for: now).notes, id: \.self) { note in
                        Text("• \(note)").font(.caption).foregroundStyle(.orange)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            if scheduler.minimized {
                HStack {
                    Label("Session minimized in the Dock.", systemImage: "arrow.down.right.and.arrow.up.left")
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Bring it back") { restore() }
                }
            }

            if scheduler.waitingForCall {
                Label("Waiting for your call to end", systemImage: "phone.fill").foregroundStyle(.secondary)
            }

            if slots.isEmpty {
                Text("Rest day. Sessions run Monday to Friday, 9 to 5.").foregroundStyle(.secondary)
            } else {
                Text("Today · \(store.doneCount(on: now)) of \(slots.count) done").font(.subheadline.bold())
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(slots) { slot in
                        let record = store.record(day: day, slot: slot.index)
                        HStack(spacing: 8) {
                            Image(systemName: icon(record?.status)).foregroundStyle(color(record?.status)).frame(width: 16)
                            Text(slot.timeText).monospacedDigit().frame(width: 70, alignment: .leading).foregroundStyle(.secondary)
                            Text(slot.session.title)
                            Spacer()
                            Text(slot.session.kind.label).font(.caption).foregroundStyle(.secondary)
                        }
                        .font(.callout)
                    }
                }
            }

            Divider()
            HStack(spacing: 16) {
                stat("\(week.sessions)", "sessions this week")
                stat("\(week.swings)", "swings")
                stat("\(week.minutes)", "minutes")
            }
            Divider()

            HStack {
                Menu("Start a workout") {
                    ForEach(Program.workouts) { w in Button(w.title) { startWorkout(w) } }
                }
                .fixedSize()
                Button("Next session now") { scheduler.startNow() }
                    .disabled(scheduler.nextOpenSlot() == nil || scheduler.overlayVisible)
                Spacer()
                Toggle(isOn: Binding(
                    get: { store.settings.voiceEnabled },
                    set: { on in store.updateSettings { $0.voiceEnabled = on }; if !on { Speech.shared.stop() } }
                )) { Image(systemName: store.settings.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill") }
                .toggleStyle(.button)
                .help(store.settings.voiceEnabled ? "Mute spoken cues" : "Turn spoken cues on")
            }
            HStack {
                Button("Open dashboard") { openDashboard() }
                PauseControls(store: store)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 400)
    }

    /// The headline of the menu: what is coming up and how long until it.
    private func nextSession(_ slot: Slot?, now: Date) -> some View {
        let cal = Calendar.current
        let minutesNow = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let wait = slot.map { $0.minute - minutesNow } ?? 0
        return VStack(alignment: .leading, spacing: 2) {
            if let slot {
                Text(wait <= 0 ? "Due now: \(slot.session.title)" : "Next: \(slot.session.title) at \(slot.timeText)")
                    .font(.title3.bold())
                if wait > 0 {
                    Text(Self.relative(minutes: wait)).font(.callout).foregroundStyle(.secondary)
                }
            } else {
                Text("No more sessions today").font(.title3.bold())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.orange.opacity(slot != nil && wait <= 0 ? 0.25 : 0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    private static func relative(minutes: Int) -> String {
        guard minutes >= 60 else { return "in \(minutes) min" }
        let (h, m) = (minutes / 60, minutes % 60)
        return m == 0 ? "in \(h) h" : "in \(h) h \(m) min"
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value).font(.title2.bold().monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func icon(_ status: SessionRecord.Status?) -> String {
        switch status {
        case .done: "checkmark.circle.fill"
        case .skipped: "forward.circle.fill"
        case .missed: "minus.circle"
        case nil: "circle"
        }
    }

    private func color(_ status: SessionRecord.Status?) -> Color {
        switch status {
        case .done: .green
        case .skipped: .orange
        case .missed: .secondary
        case nil: .secondary
        }
    }
}

/// Browse every move: 3D model or video, plus how-to and your current reps and weight.
struct LibraryView: View {
    let store: Store
    @State private var selection: String? = Library.all.first?.id
    @State private var search = ""

    var body: some View {
        // The detail pane must fit beside the 260pt list at the dashboard's 1000pt minimum width; when it
        // didn't, the HStack overflowed and centred, pushing the list's first letters off the window edge.
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                TextField("Search \(Library.all.count) moves or muscles", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .padding(10)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(ExerciseCategory.allCases, id: \.self) { section($0) }
                    }
                    .padding(.bottom, 10)
                }
            }
            .frame(width: 260)
            Divider()
            Group {
            if let id = selection {
                let exercise = Library.exercise(id)
                HStack(alignment: .top, spacing: 24) {
                    ExerciseVisual(exercise: exercise)
                        .frame(minWidth: 320, maxWidth: .infinity, maxHeight: .infinity)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(exercise.name).font(.largeTitle.bold())
                            HStack(spacing: 8) {
                                badge(exercise.level.label)
                                badge(exercise.category.rawValue)
                                if exercise.introWeek > Program.programWeek(start: store.startDate, on: Date()) {
                                    badge("Joins your plan in week \(exercise.introWeek)")
                                }
                            }
                            if exercise.kind == .bell {
                                let p = store.progress[id] ?? ExerciseProgress(for: exercise)
                                Text("Your current target: \(p.reps) \(exercise.timed ? "s" : "reps") @ \(Kettlebell.label(p.weightIndex))")
                                    .foregroundStyle(.orange)
                            }
                            if !exercise.primary.isEmpty {
                                MuscleMapView(primary: exercise.primary, secondary: exercise.secondary, height: 200)
                            }
                            if exercise.kind == .bell {
                                let p = store.progress[id] ?? ExerciseProgress(for: exercise)
                                PlateDiagram(weightIndex: p.weightIndex)
                            }
                            ExerciseInfo(exercise: exercise)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minWidth: 300, idealWidth: 420, maxWidth: 440)
                }
                .padding(24)
            }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text).font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 3)
            .background(Color.primary.opacity(0.1), in: Capsule())
    }

    private func matches(_ e: Exercise) -> Bool {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return true }
        return e.name.lowercased().contains(q) || (e.primary + e.secondary).contains { $0.label.lowercased().contains(q) }
            || e.category.rawValue.lowercased().contains(q)
    }

    @ViewBuilder
    private func section(_ category: ExerciseCategory) -> some View {
        let moves = Library.all.filter { $0.category == category && matches($0) }
        if !moves.isEmpty {
            Text("\(category.rawValue) · \(moves.count)").font(.caption.bold()).foregroundStyle(.secondary).textCase(.uppercase)
                .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 4)
            ForEach(moves) { e in
                LibraryRow(name: e.name, selected: selection == e.id) { selection = e.id }
            }
        }
    }
}

/// One selectable move in the library list: accent background when selected, light highlight on hover.
private struct LibraryRow: View {
    let name: String
    let selected: Bool
    let select: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: select) {
            Text(name)
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(selected ? Color.accentColor : hovering ? Color.primary.opacity(0.1) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
