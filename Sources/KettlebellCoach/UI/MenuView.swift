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

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kettlebell Buddy").font(Theme.font(22, .light)).textCase(.lowercase)
                    Caps("Week \(programWeek) · \(programWeek <= Program.fundamentalsWeeks ? "Fundamentals" : "Swings unlocked")", size: 11)
                }
                Spacer()
                let streak = store.streak(now: now)
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill").foregroundStyle(streak > 0 ? Theme.signal : Theme.screenSoft).accessibilityHidden(true)
                    Text(streak > 0 ? "\(streak) day streak" : "Start a streak today").font(Theme.font(14, .medium).monospacedDigit())
                }
                .accessibilityElement(children: .combine)
                .displayPanel(padding: 10, radius: 10)
            }

            if !slots.isEmpty { nextSession(scheduler.nextOpenSlot(now: now), now: now) }

            if Program.isTrainingDay(now) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Caps("Check-in")
                        Spacer()
                        Button { updateCheckIn() } label: { DashKeyLabel(store.checkIn(for: now) == nil ? "Check in now" : "Update") }
                            .buttonStyle(.dashKey())
                            .disabled(scheduler.overlayVisible)
                    }
                    Text(store.checkIn(for: now)?.summary ?? "Not yet. It opens with your first session.")
                        .font(Theme.font(14)).foregroundStyle(Theme.soft)
                    ForEach(store.plan(for: now).notes, id: \.self) { note in
                        Text("• \(note)").font(Theme.font(13, .medium))
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: 12, radius: 12)
            }

            if scheduler.minimized {
                HStack {
                    Label("Session minimized in the Dock.", systemImage: "arrow.down.right.and.arrow.up.left")
                        .font(Theme.font(14, .medium))
                    Spacer()
                    Button { restore() } label: { DashKeyLabel("Bring it back") }
                        .buttonStyle(.dashKey())
                }
            }

            if scheduler.waitingForCall {
                Label("Waiting for your call to end", systemImage: "phone.fill").foregroundStyle(Theme.soft)
            }

            if slots.isEmpty {
                Text("Rest day. Sessions run Monday to Friday, 9 to 5.").foregroundStyle(Theme.soft)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Caps("Today · \(store.doneCount(on: now)) of \(slots.count) done")
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(slots.enumerated()), id: \.element.id) { n, slot in
                            let record = store.record(day: day, slot: slot.index)
                            if n > 0 { Rectangle().fill(Theme.hair).frame(height: 1) }
                            HStack(spacing: 10) {
                                Image(systemName: icon(record?.status)).foregroundStyle(color(record?.status)).frame(width: 16)
                                Text(slot.timeText).font(Theme.font(14, .medium).monospacedDigit())
                                    .frame(width: 66, alignment: .leading)
                                Text(slot.session.title).font(Theme.font(14))
                                Spacer()
                                Text(slot.session.kind.label).font(Theme.capsFont(10)).textCase(.uppercase).tracking(0.4)
                                    .foregroundStyle(Theme.soft)
                            }
                            .padding(.vertical, 7)
                        }
                    }
                    .padding(.horizontal, 12)
                    .card(padding: 0, radius: 12)
                }
            }

            HStack(spacing: 0) {
                stat("\(week.sessions)", "sessions this week")
                Spacer()
                stat("\(week.swings)", "swings")
                Spacer()
                stat("\(week.minutes)", "minutes")
            }
            .padding(.vertical, 10)
            .overlay(alignment: .top) { Rectangle().fill(Theme.hair).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hair).frame(height: 1) }

            HStack(spacing: 10) {
                Menu {
                    ForEach(Program.workouts) { w in Button(w.title) { startWorkout(w) } }
                } label: {
                    DashKeyLabel("Start a workout")
                }
                .menuStyle(.button)
                .buttonStyle(.dashKey())
                .menuIndicator(.hidden)
                .fixedSize()
                Button { scheduler.startNow() } label: { DashKeyLabel("Next session now") }
                    .buttonStyle(.dashKey(.signal))
                    .disabled(scheduler.nextOpenSlot() == nil || scheduler.overlayVisible)
                Spacer()
                Toggle(isOn: Binding(
                    get: { store.settings.voiceEnabled },
                    set: { on in store.updateSettings { $0.voiceEnabled = on }; if !on { Speech.shared.stop() } }
                )) { Image(systemName: store.settings.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill") }
                .toggleStyle(DashKeyToggleStyle())
                .help(store.settings.voiceEnabled ? "Mute spoken cues" : "Turn spoken cues on")
            }
            HStack(spacing: 10) {
                Button { openDashboard() } label: { DashKeyLabel("Open dashboard") }
                    .buttonStyle(.dashKey())
                PauseControls(store: store)
                Spacer()
                Button { NSApp.terminate(nil) } label: { DashKeyLabel("Quit") }
                    .buttonStyle(.dashKey())
            }
        }
        .padding(16)
        .frame(width: 400)
        .font(Theme.font(14))
        .themeGround()
        .preferredColorScheme(.light)
    }

    /// The headline of the menu: what is coming up and how long until it, on a small display.
    private func nextSession(_ slot: Slot?, now: Date) -> some View {
        let cal = Calendar.current
        let minutesNow = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        let wait = slot.map { $0.minute - minutesNow } ?? 0
        let due = slot != nil && wait <= 0
        return HStack(alignment: .top, spacing: 10) {
            // The dot is lit while a session is due.
            Circle().fill(due ? Theme.signal : Theme.screenRule).frame(width: 10, height: 10).padding(.top, 7)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                if let slot {
                    Text(wait <= 0 ? "Due now: \(slot.session.title)" : "Next: \(slot.session.title) at \(slot.timeText)")
                        .font(Theme.font(20, .light))
                    if wait > 0 {
                        Text(Self.relative(minutes: wait)).font(Theme.font(14)).foregroundStyle(Theme.screenSoft)
                    }
                } else {
                    Text("No more sessions today").font(Theme.font(20, .light))
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .displayPanel(padding: 14, radius: 12)
    }

    private static func relative(minutes: Int) -> String {
        guard minutes >= 60 else { return "in \(minutes) min" }
        let (h, m) = (minutes / 60, minutes % 60)
        return m == 0 ? "in \(h) h" : "in \(h) h \(m) min"
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(Theme.font(28, .light).monospacedDigit())
            Caps(label, size: 10)
        }
        .accessibilityElement(children: .combine)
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
        case .done: Theme.ink
        case .skipped, .missed, nil: Theme.soft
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
            Rectangle().fill(Theme.hair).frame(width: 1)
            Group {
            if let id = selection {
                let exercise = Library.exercise(id)
                HStack(alignment: .top, spacing: 24) {
                    ExerciseVisual(exercise: exercise)
                        .frame(minWidth: 320, maxWidth: .infinity, maxHeight: .infinity)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(exercise.name).font(Theme.font(34, .light))
                            HStack(spacing: 8) {
                                DashTag(exercise.level.label)
                                DashTag(exercise.category.rawValue)
                                if exercise.introWeek > Program.programWeek(start: store.startDate, on: Date()) {
                                    DashTag("Joins your plan in week \(exercise.introWeek)")
                                }
                            }
                            if exercise.kind == .bell {
                                let p = store.progress[id] ?? ExerciseProgress(for: exercise)
                                Text("Your current target: \(p.reps) \(exercise.timed ? "s" : "reps") @ \(Kettlebell.label(p.weightIndex))")
                                    .font(Theme.font(16, .medium))
                                    .displayPanel(padding: 12, radius: 10)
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
        .font(Theme.font(15))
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
            Caps("\(category.rawValue) · \(moves.count)", size: 11)
                .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 4)
            ForEach(moves) { e in
                LibraryRow(name: e.name, selected: selection == e.id) { selection = e.id }
            }
        }
    }
}

/// One selectable move in the library list: the dark key when selected, a light highlight on hover.
private struct LibraryRow: View {
    let name: String
    let selected: Bool
    let select: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: select) {
            Text(name)
                .font(Theme.font(15, selected ? .medium : .regular))
                .foregroundStyle(selected ? Theme.screenText : Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(selected ? Theme.ink : hovering ? Theme.hair.opacity(0.55) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
