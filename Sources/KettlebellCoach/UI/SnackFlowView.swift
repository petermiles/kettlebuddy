import Combine
import SwiftUI

/// One set (or one side of a set) in the guided snack.
struct SnackStep {
    let itemIndex: Int
    let set: Int
    let side: String?
}

enum SnackOutcome {
    case done(ExerciseProgress.Rating?)
    case skipped(String)
    case snoozed
}

/// The full-screen flow: prompt → guided sets with rest timers → effort rating.
struct SnackFlowView: View {
    let slot: Slot
    /// Why today's plan was adjusted (check-in, recent days).
    var notes: [String] = []
    let snoozesLeft: Int
    let minimize: () -> Void
    let finish: (SnackOutcome) -> Void

    @State private var stage = Stage.prompt
    @State private var skipReason = ""
    @State private var stepIndex = 0
    @State private var resting = false
    @State private var deadline: Date?
    @State private var now = Date()

    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    enum Stage { case prompt, skipping, active, rate }

    private var snack: Snack { slot.snack }

    private var steps: [SnackStep] {
        snack.items.enumerated().flatMap { i, item in
            (1...item.sets).flatMap { set in
                (item.perSide ? ["Right side", "Left side"] : [nil]).map { SnackStep(itemIndex: i, set: set, side: $0) }
            }
        }
    }

    private var firstWeight: Int? { snack.items.compactMap(\.weightIndex).first }

    var body: some View {
        ZStack {
            Color(white: 0.08).ignoresSafeArea()
            Group {
                switch stage {
                case .prompt: prompt
                case .skipping: skipping
                case .active: active
                case .rate: rate
                }
            }
            .padding(48)
        }
        .foregroundStyle(.white)
        .overlay(alignment: .topTrailing) { MinimizeButton(minimize: minimize) }
        .preferredColorScheme(.dark)
        .onReceive(ticker) { tick($0) }
        .onAppear {
            // Debug: --mute silences voice, --autostart jumps straight into the guided sets.
            if CommandLine.arguments.contains("--mute") { Speech.shared.enabled = false }
            if CommandLine.arguments.contains("--autostart") { begin() }
        }
    }

    // MARK: Prompt

    private var prompt: some View {
        HStack(alignment: .top, spacing: 60) {
            VStack(alignment: .leading, spacing: 22) {
                Text("Kettlebell snack · \(slot.timeText)").font(.title3).foregroundStyle(.secondary)
                Text(snack.title).font(.system(size: 56, weight: .bold))
                Text("\(snack.kind.label) · about \(snack.minutes) min").font(.title2).foregroundStyle(.secondary)

                if !notes.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Tailored for today", systemImage: "heart.text.square").font(.headline).foregroundStyle(.orange)
                        ForEach(notes, id: \.self) { Text("• \($0)").fixedSize(horizontal: false, vertical: true) }
                    }
                    .padding(16)
                    .frame(maxWidth: 620, alignment: .leading)
                    .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                }

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(snack.items) { item in
                        HStack {
                            Text(item.exercise.name).font(.title3.bold())
                            Spacer(minLength: 24)
                            Text(item.amountText).monospacedDigit()
                            if let w = item.weightIndex {
                                Text("@ \(Kettlebell.label(w))").foregroundStyle(.orange)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 620)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))

                HStack(spacing: 14) {
                    Button { begin() } label: {
                        Text("Start").font(.title2.bold()).frame(width: 180, height: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .keyboardShortcut(.defaultAction)

                    Button { finish(.snoozed) } label: {
                        Text("Snooze \(Scheduler.snoozeMinutes) min (\(snoozesLeft) left)").frame(height: 32)
                    }
                    .disabled(snoozesLeft <= 0)

                    Button("Skip…") { stage = .skipping }
                }
                .controlSize(.large)
            }
            if let w = firstWeight {
                PlateDiagram(weightIndex: w)
                    .padding(24)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private var skipping: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Skip \(snack.title)?").font(.largeTitle.bold())
            Text("Type why. It goes in your log so you can spot patterns.").foregroundStyle(.secondary)
            TextField("Reason", text: $skipReason)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .frame(width: 520)
            HStack {
                Button("Skip this snack") { finish(.skipped(skipReason.trimmingCharacters(in: .whitespaces))) }
                    .disabled(skipReason.trimmingCharacters(in: .whitespaces).count < 3)
                    .keyboardShortcut(.defaultAction)
                Button("Back") { stage = stepIndex > 0 ? .active : .prompt }
            }
            .controlSize(.large)
        }
    }

    // MARK: Guided sets

    private var active: some View {
        let step = steps[stepIndex]
        let item = snack.items[step.itemIndex]
        let exercise = item.exercise
        return HStack(alignment: .top, spacing: 36) {
            ExerciseVisual(exercise: exercise)
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 18) {
                ProgressView(value: Double(stepIndex), total: Double(steps.count))
                    .tint(.orange)
                Text(exercise.name).font(.system(size: 40, weight: .bold))
                Text(setLabel(step, item)).font(.title2).foregroundStyle(.secondary)

                if let w = item.weightIndex {
                    PlateDiagram(weightIndex: w, compact: true)
                }

                ScrollView {
                    ExerciseInfo(exercise: exercise, showWhy: step.set == 1 && step.side != "Left side")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                controls(step, item)
            }
            .frame(width: 520)
        }
    }

    private func setLabel(_ step: SnackStep, _ item: SnackItem) -> String {
        let amount = item.reps.map { "\($0) reps" } ?? "\(item.seconds ?? 0) seconds"
        let side = step.side.map { " · \($0)" } ?? ""
        return "Set \(step.set) of \(item.sets)\(side) · \(amount)"
    }

    @ViewBuilder
    private func controls(_ step: SnackStep, _ item: SnackItem) -> some View {
        let remaining = deadline.map { max(Int($0.timeIntervalSince(now).rounded(.up)), 0) }
        VStack(alignment: .leading, spacing: 12) {
            if resting {
                Text("Rest \(remaining ?? 0) s").font(.system(size: 48, weight: .bold).monospacedDigit())
                if let next = nextStepDescription() {
                    Text("Next: \(next)").foregroundStyle(.secondary)
                }
                Button("Skip rest") { endRest() }.controlSize(.large)
            } else if item.seconds != nil {
                if let remaining {
                    Text("\(remaining) s").font(.system(size: 48, weight: .bold).monospacedDigit())
                } else {
                    Button { startTimedSet(item) } label: {
                        Text("Start \(item.seconds ?? 0) s timer").font(.title3.bold()).frame(width: 220, height: 40)
                    }
                    .buttonStyle(.borderedProminent).tint(.orange)
                    .keyboardShortcut(.defaultAction)
                }
            } else {
                Button { completeStep() } label: {
                    Text("Set done").font(.title3.bold()).frame(width: 220, height: 40)
                }
                .buttonStyle(.borderedProminent).tint(.orange)
                .keyboardShortcut(.defaultAction)
            }
            Button("Stop early…") { stage = .skipping }
                .buttonStyle(.link)
                .foregroundStyle(.secondary)
        }
        .controlSize(.large)
    }

    private func nextStepDescription() -> String? {
        guard stepIndex + 1 < steps.count else { return nil }
        let next = steps[stepIndex + 1]
        let item = snack.items[next.itemIndex]
        return "\(item.exercise.name), set \(next.set)\(next.side.map { ", \($0.lowercased())" } ?? "")"
    }

    // MARK: Rating

    private var rate: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Nice work.").font(.system(size: 56, weight: .bold))
            Text("How did the bell work feel? This tunes your reps and weight.").font(.title3).foregroundStyle(.secondary)
            HStack(spacing: 14) {
                ForEach(ExerciseProgress.Rating.allCases, id: \.self) { r in
                    Button { finish(.done(r)) } label: {
                        Text(r.label).font(.title3.bold()).frame(width: 170, height: 40)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(r == .right ? .orange : .gray)
                }
            }
            .controlSize(.large)
            Text("Too easy twice in a row adds reps, then weight. Too hard backs off right away.")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Flow

    private func begin() {
        stage = .active
        stepIndex = 0
        announceStep()
    }

    private func announceStep() {
        let step = steps[stepIndex]
        let item = snack.items[step.itemIndex]
        let amount = item.reps.map { "\($0) reps" } ?? "\(item.seconds ?? 0) seconds"
        let side = step.side.map { ", \($0)" } ?? ""
        if step.set == 1 && step.side != "Left side" {
            Speech.shared.say("\(item.exercise.name). \(amount)\(side). \(item.exercise.cues.first ?? "")")
        } else {
            Speech.shared.say("Set \(step.set)\(side). \(amount).")
        }
    }

    private func startTimedSet(_ item: SnackItem) {
        deadline = Date().addingTimeInterval(TimeInterval(item.seconds ?? 0))
        Speech.shared.say("Go")
    }

    private func completeStep() {
        deadline = nil
        guard stepIndex + 1 < steps.count else {
            Speech.shared.say("Done. Nice work.")
            if snack.items.contains(where: { $0.weightIndex != nil }) {
                stage = .rate
            } else {
                finish(.done(nil))
            }
            return
        }
        let current = steps[stepIndex]
        let next = steps[stepIndex + 1]
        let item = snack.items[current.itemIndex]
        let rest: Int
        if next.itemIndex == current.itemIndex && next.set == current.set {
            rest = 5 // switching sides
        } else if next.itemIndex != current.itemIndex {
            rest = 20
        } else {
            rest = item.restSeconds
        }
        resting = true
        deadline = Date().addingTimeInterval(TimeInterval(rest))
        Speech.shared.say(rest <= 5 ? "Switch sides" : "Rest \(rest) seconds")
    }

    private func endRest() {
        resting = false
        deadline = nil
        stepIndex += 1
        announceStep()
    }

    private func tick(_ date: Date) {
        now = date
        guard stage == .active, let deadline, date >= deadline else { return }
        if resting {
            endRest()
        } else {
            Speech.shared.say("Time")
            completeStep()
        }
    }
}

/// Shown on every other display while a snack is open.
struct BlockerView: View {
    let minimize: () -> Void

    var body: some View {
        ZStack {
            Color(white: 0.08).ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "dumbbell.fill").font(.system(size: 64))
                Text("Kettlebell snack time").font(.largeTitle.bold())
                Text("It's waiting on your main display.").foregroundStyle(.secondary)
            }
            .foregroundStyle(.white)
        }
        .overlay(alignment: .topTrailing) { MinimizeButton(minimize: minimize) }
    }
}
