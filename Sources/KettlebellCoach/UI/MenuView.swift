import SwiftUI

struct MenuView: View {
    let store: Store
    let scheduler: Scheduler
    let updateCheckIn: () -> Void
    let restore: () -> Void
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let now = Date()
        let slots = store.slots(for: now)
        let day = Store.dayKey(now)
        let week = store.weekTotals(now: now)
        let programWeek = Program.programWeek(start: store.startDate, on: now)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kettlebell Coach").font(.headline)
                    Text("Week \(programWeek) · \(programWeek <= Program.fundamentalsWeeks ? "Fundamentals" : "Swings unlocked")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Label("\(store.streak(now: now)) day streak", systemImage: "flame.fill").foregroundStyle(.orange)
            }

            if Program.isTrainingDay(now) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Check-in").font(.subheadline.bold())
                        Spacer()
                        Button(store.checkIn(for: now) == nil ? "Check in now" : "Update") { updateCheckIn() }
                            .disabled(scheduler.overlayVisible)
                    }
                    Text(store.checkIn(for: now)?.summary ?? "Not yet. It opens with your first snack.")
                        .font(.callout).foregroundStyle(.secondary)
                    ForEach(store.plan(for: now).notes, id: \.self) { note in
                        Text("• \(note)").font(.caption).foregroundStyle(.orange)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            if scheduler.minimized {
                HStack {
                    Label("Snack minimized. It comes back in \(Int(OverlayController.returnAfter / 60)) min.", systemImage: "arrow.down.right.and.arrow.up.left")
                        .foregroundStyle(.orange)
                    Spacer()
                    Button("Bring it back") { restore() }
                }
            }

            if scheduler.waitingForCall {
                Label("Waiting for your call to end", systemImage: "phone.fill").foregroundStyle(.secondary)
            }

            if slots.isEmpty {
                Text("Rest day. Snacks run Monday to Friday, 9 to 5.").foregroundStyle(.secondary)
            } else {
                Text("Today · \(store.doneCount(on: now)) of \(slots.count) done").font(.subheadline.bold())
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(slots) { slot in
                        let record = store.record(day: day, slot: slot.index)
                        HStack(spacing: 8) {
                            Image(systemName: icon(record?.status)).foregroundStyle(color(record?.status)).frame(width: 16)
                            Text(slot.timeText).monospacedDigit().frame(width: 70, alignment: .leading).foregroundStyle(.secondary)
                            Text(slot.snack.title)
                            Spacer()
                            Text(slot.snack.kind.label).font(.caption).foregroundStyle(.secondary)
                        }
                        .font(.callout)
                    }
                }
            }

            Divider()
            HStack(spacing: 16) {
                stat("\(week.snacks)", "snacks this week")
                stat("\(week.swings)", "swings")
                stat("\(week.minutes)", "minutes")
            }
            Divider()

            HStack {
                Button("Start next snack now") { scheduler.startNow() }
                    .disabled(scheduler.nextOpenSlot() == nil || scheduler.overlayVisible)
                Button("Exercise library") {
                    openWindow(id: "library")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 400)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading) {
            Text(value).font(.title2.bold().monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func icon(_ status: SnackRecord.Status?) -> String {
        switch status {
        case .done: "checkmark.circle.fill"
        case .skipped: "forward.circle.fill"
        case .missed: "xmark.circle"
        case nil: "circle"
        }
    }

    private func color(_ status: SnackRecord.Status?) -> Color {
        switch status {
        case .done: .green
        case .skipped: .orange
        case .missed: .red
        case nil: .secondary
        }
    }
}

/// Browse every move: 3D model or video, plus how-to and your current reps and weight.
struct LibraryView: View {
    let store: Store
    @State private var selection: String? = Library.all.first?.id

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Kettlebell") { rows(.bell) }
                Section("No weight") { rows(.bodyweight) }
                Section("Mobility") { rows(.mobility) }
            }
            .navigationSplitViewColumnWidth(240)
        } detail: {
            if let id = selection {
                let exercise = Library.exercise(id)
                HStack(alignment: .top, spacing: 24) {
                    ExerciseVisual(exercise: exercise)
                        .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(exercise.name).font(.largeTitle.bold())
                            if exercise.kind == .bell {
                                let p = store.progress[id] ?? ExerciseProgress(for: exercise)
                                Text("Your current target: \(p.reps) reps @ \(Kettlebell.label(p.weightIndex))")
                                    .foregroundStyle(.orange)
                                PlateDiagram(weightIndex: p.weightIndex)
                            }
                            ExerciseInfo(exercise: exercise)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(width: 440)
                }
                .padding(24)
            }
        }
    }

    private func rows(_ kind: ExerciseKind) -> some View {
        ForEach(Library.all.filter { $0.kind == kind }) { e in
            Text(e.name).tag(e.id)
        }
    }
}
