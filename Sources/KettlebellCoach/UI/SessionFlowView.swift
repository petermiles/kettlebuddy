import Combine
import SwiftUI

/// One set (or one side of a set) in the guided session.
struct SessionStep {
    let itemIndex: Int
    let set: Int
    let side: Side?
    /// The item's first step: announce the move and its cues.
    let first: Bool
}

enum SessionOutcome {
    /// Finished. `feedback` holds each rated move in session order; `weights` the dial setting actually used where it
    /// differs from the plan (exercise id → dial index); `added` the moves you tacked on at the end.
    case done([MoveFeedback], weights: [String: Int], added: [SessionItem])
    case skipped(String)
    case snoozed
}

/// Secondary text that stays readable on the dark background from across the room.
private let softText = Color.white.opacity(0.75)

/// The full-screen flow: prompt → guided sets with rest timers → summary and a rating for each move.
struct SessionFlowView: View {
    let slot: Slot
    /// Why today's plan was adjusted (check-in, recent days).
    var notes: [String] = []
    let snoozesLeft: Int
    let minimize: () -> Void
    let finish: (SessionOutcome) -> Void

    @State private var stage = Stage.prompt
    /// Where "Back" returns to from the skip screen.
    @State private var skipFrom = Stage.prompt
    @State private var skipReason = ""
    @State private var showOtherReason = false
    @State private var pausedBySkip = false
    @State private var stepIndex = 0
    @State private var phase = Phase.work
    /// When the running countdown ends; nil while paused or when nothing is counting.
    @State private var deadline: Date?
    @State private var countTotal: TimeInterval = 1
    @State private var pausedRemaining: TimeInterval?
    @State private var stepStart = Date()
    @State private var showDetails = false
    @State private var startedAt = Date()
    @State private var endedAt: Date?
    @State private var now = Date()
    /// Bell weights you changed on the finish screen (exercise id → dial index), e.g. kept last round's plates.
    @State private var usedWeights: [String: Int] = [:]
    /// How each move felt on the finish screen (exercise id → feedback). Unrated moves stay as they were.
    @State private var feedback: [String: MoveFeedback] = [:]
    /// Moves added on the finish screen, done after the planned ones.
    @State private var extraItems: [SessionItem] = []
    @FocusState private var reasonFocused: Bool

    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    enum Stage { case prompt, skipping, active, rate }

    /// What the current step is doing: waiting for the dial change, the 3 s lead-in, the set itself, or rest.
    enum Phase { case dial, getReady, work, rest }

    private static let skipReasons = ["In a meeting", "Pain or injury", "Low energy", "Away from my desk"]
    private static let getReadySeconds = 3.0
    private static let cueSeconds = 6.0

    private var session: Session {
        var s = slot.session
        s.items += extraItems
        return s
    }

    private var steps: [SessionStep] {
        session.items.enumerated().flatMap { i, item in
            item.sideSets.enumerated().map { n, s in SessionStep(itemIndex: i, set: s.set, side: s.side, first: n == 0) }
        }
    }

    private var firstWeight: Int? { session.items.compactMap(\.weightIndex).first }

    private var kindTitle: String {
        switch session.kind {
        case .strength: "Kettlebell session"
        case .mobility: "Mobility break"
        case .skill: "Skill practice"
        }
    }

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
        .font(.system(size: 17))
        .foregroundStyle(.white)
        .overlay(alignment: .topTrailing) { MinimizeButton(minimize: minimize) }
        .preferredColorScheme(.dark)
        .onReceive(ticker) { tick($0) }
        .onAppear {
            // Debug: --mute silences voice, --autostart jumps straight into the guided sets.
            if CommandLine.arguments.contains("--mute") { Speech.shared.enabled = false }
            if CommandLine.arguments.contains("--autostart") { begin() }
            // Debug: --stage rest|rate|skip jumps to that screen.
            let a = CommandLine.arguments
            if let i = a.firstIndex(of: "--stage"), i + 1 < a.count {
                switch a[i + 1] {
                case "rest": begin(); completeStep()
                case "rate": stage = .rate
                case "skip": stage = .skipping
                default: break
                }
            }
        }
    }

    // MARK: Prompt

    private var prompt: some View {
        VStack(spacing: 26) {
            Text("\(kindTitle) · \(slot.timeText)")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(softText)
            Text(session.title)
                .font(.system(size: 72, weight: .bold))
                .multilineTextAlignment(.center)
            Text("About \(session.minutes) min")
                .font(.system(size: 24))
                .foregroundStyle(softText)

            HStack(alignment: .center, spacing: 48) {
                VStack(spacing: 18) {
                    if !notes.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Tailored for today", systemImage: "heart.text.square")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(.orange)
                            ForEach(notes, id: \.self) {
                                Text("• \($0)")
                                    .font(.system(size: 18))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(session.items) { item in
                            HStack {
                                Text(item.exercise.name).font(.system(size: 22, weight: .bold))
                                Spacer(minLength: 24)
                                Text(item.amountText).font(.system(size: 20)).monospacedDigit()
                                if let w = item.weightIndex {
                                    Text("@ \(Kettlebell.label(w))")
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                    .padding(22)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                }
                .frame(maxWidth: 680)

                if let w = firstWeight {
                    PlateDiagram(weightIndex: w)
                        .padding(24)
                        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                }
            }

            HStack(spacing: 16) {
                Button { begin() } label: {
                    Text("Start").font(.system(size: 24, weight: .bold)).frame(width: 220, height: 56)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .keyboardShortcut(.defaultAction)

                Button { finish(.snoozed) } label: {
                    Text("Snooze \(Scheduler.snoozeMinutes) min (\(snoozesLeft) left)")
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 300, height: 56)
                }
                .buttonStyle(.bordered)
                .disabled(snoozesLeft <= 0)

                Button { openSkip() } label: {
                    Text("Skip…").font(.system(size: 20, weight: .semibold)).frame(width: 160, height: 56)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)

            Text("Minimize = keep it in the Dock · Snooze = remind me in \(Scheduler.snoozeMinutes) min")
                .font(.system(size: 17))
                .foregroundStyle(softText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Skip

    private var skipping: some View {
        VStack(spacing: 24) {
            Text("Skip \(session.title)?").font(.system(size: 48, weight: .bold)).multilineTextAlignment(.center)
            Text("Pick a reason. It goes in your log so you can spot patterns.")
                .font(.system(size: 21))
                .foregroundStyle(softText)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                ForEach(Self.skipReasons, id: \.self) { reason in
                    Button { finish(.skipped(reason)) } label: {
                        Text(reason).font(.system(size: 21, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .buttonStyle(.bordered)
                }
                Button { showOtherReason = true } label: {
                    Text("Other…").font(.system(size: 21, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.bordered)
            }
            .frame(maxWidth: 840)

            if showOtherReason {
                VStack(spacing: 12) {
                    TextField("Reason", text: $skipReason)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 20))
                        .frame(width: 520)
                        .focused($reasonFocused)
                        .onAppear { reasonFocused = true }
                    Button("Skip this session") { finish(.skipped(trimmedReason)) }
                        .buttonStyle(.borderedProminent)
                        .tint(.orange)
                        .font(.system(size: 19, weight: .semibold))
                        .disabled(trimmedReason.isEmpty)
                        .keyboardShortcut(.defaultAction)
                    Text("Type a few words, then press Return. Skip stays off until you do, so your log always says why.")
                        .font(.system(size: 16))
                        .foregroundStyle(softText)
                        .multilineTextAlignment(.center)
                }
                .controlSize(.large)
            }

            Button("Back") { closeSkip() }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .font(.system(size: 19, weight: .semibold))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var trimmedReason: String { skipReason.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func openSkip() {
        skipFrom = stage
        skipReason = ""
        showOtherReason = false
        // Freeze the running countdown while the skip screen is up.
        if stage == .active, deadline != nil {
            togglePause()
            pausedBySkip = true
        }
        stage = .skipping
    }

    private func closeSkip() {
        stage = skipFrom
        if pausedBySkip {
            pausedBySkip = false
            togglePause()
        }
    }

    // MARK: Guided sets

    private var active: some View {
        VStack(spacing: 22) {
            progressHeader
            if phase == .rest, stepIndex + 1 < steps.count {
                restScreen
            } else {
                workScreen
            }
        }
        .background(keys)
    }

    /// Hidden buttons give Space, Return and P as shortcuts without needing any view to hold focus.
    private var keys: some View {
        ZStack {
            Button("", action: primaryAction).keyboardShortcut(.space, modifiers: [])
            Button("", action: primaryAction).keyboardShortcut(.return, modifiers: [])
            Button("", action: togglePause).keyboardShortcut("p", modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var progressHeader: some View {
        let done = stepIndex + (phase == .rest ? 1 : 0)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Step \(stepIndex + 1) of \(steps.count)\(phase == .rest ? " · rest" : "")")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(softText)
            ThickProgressBar(value: Double(done) / Double(max(steps.count, 1)))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var workScreen: some View {
        let step = steps[stepIndex]
        let item = session.items[step.itemIndex]
        let exercise = item.exercise
        return HStack(alignment: .top, spacing: 36) {
            ExerciseVisual(exercise: exercise)
                .frame(minWidth: 640, maxWidth: .infinity, maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(setText(step, item))
                            .font(.system(size: 64, weight: .bold))
                        Text(amountText(item))
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(.orange)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    if phase != .dial {
                        VStack(spacing: 6) {
                            CountdownRing(fraction: ringFraction, seconds: remainingSeconds, tint: ringTint, size: 150)
                            Text(ringCaption(item)).font(.system(size: 17, weight: .semibold)).foregroundStyle(softText)
                        }
                    }
                }

                if let side = step.side {
                    Text("\(side.label) side").font(.system(size: 32, weight: .semibold))
                }
                Text(exercise.name)
                    .font(.system(size: 34, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)

                if let w = dialChange(at: stepIndex) {
                    dialBanner(w, headline: Kettlebell.setUpText(w))
                }

                if let cue = currentCue(exercise) {
                    Text(cue)
                        .font(.system(size: 30, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .id(cue)
                        .transition(.opacity)
                        .animation(.easeInOut(duration: 0.3), value: cue)
                }

                details(exercise, step: step)

                Spacer(minLength: 0)
                controls
            }
            .frame(width: 580)
        }
    }

    private func details(_ exercise: Exercise, step: SessionStep) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { showDetails.toggle() } label: {
                Label("Details", systemImage: showDetails ? "chevron.down" : "chevron.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .buttonStyle(.plain)
            if showDetails {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if !exercise.primary.isEmpty {
                            MuscleMapView(primary: exercise.primary, secondary: exercise.secondary, height: 170)
                        }
                        ExerciseInfo(exercise: exercise, showWhy: isIntro(step))
                            .font(.system(size: 17))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 340)
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button(action: primaryAction) {
                    Text(primaryTitle).font(.system(size: 22, weight: .bold)).frame(minWidth: 200, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                if phase == .getReady || phase == .work {
                    Button(action: togglePause) {
                        Text(isPaused ? "Resume" : "Pause").font(.system(size: 20, weight: .semibold)).frame(minWidth: 100, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
            }
            Text(phase == .dial ? (Kettlebell.isAdjustable ? "Space = dial is set" : "Space = bell is ready") : "Space = done · P = pause")
                .font(.system(size: 17))
                .foregroundStyle(softText)
            Button("Stop early…") { openSkip() }
                .buttonStyle(.link)
                .font(.system(size: 17))
                .foregroundStyle(softText)
        }
        .controlSize(.large)
    }

    private var primaryTitle: String {
        switch phase {
        case .dial: Kettlebell.isAdjustable ? "Dial is set" : "Bell is ready"
        case .getReady: "Start now"
        case .work, .rest: "Set done"
        }
    }

    /// The rest screen shows the upcoming move so the mannequin can teach it before the set starts.
    private var restScreen: some View {
        let next = steps[stepIndex + 1]
        let nextItem = session.items[next.itemIndex]
        return HStack(alignment: .center, spacing: 40) {
            ExerciseVisual(exercise: nextItem.exercise)
                .frame(minWidth: 640, maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 18) {
                Text("Rest").font(.system(size: 40, weight: .bold)).foregroundStyle(ringTint)
                CountdownRing(fraction: ringFraction, seconds: remainingSeconds, tint: ringTint, size: 280)
                Text(isPaused ? "Paused" : " ").font(.system(size: 19, weight: .semibold)).foregroundStyle(softText)

                VStack(spacing: 6) {
                    Text("Up next: \(nextItem.exercise.name) · \(setText(next, nextItem))")
                        .font(.system(size: 32, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(amountText(nextItem))\(next.side.map { " · \($0.label) side" } ?? "")")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.orange)
                }

                if let w = dialChange(at: stepIndex + 1) {
                    dialBanner(w, headline: Kettlebell.setUpText(w, next: true))
                }

                Button(action: endRest) {
                    Text("Skip rest (Space)").font(.system(size: 22, weight: .bold)).frame(minWidth: 260, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .controlSize(.large)

                Text("Space = skip rest · P = pause")
                    .font(.system(size: 17))
                    .foregroundStyle(softText)
                Button("Stop early…") { openSkip() }
                    .buttonStyle(.link)
                    .font(.system(size: 17))
                    .foregroundStyle(softText)
            }
            .frame(width: 580)
        }
    }

    private func dialBanner(_ weightIndex: Int, headline: String) -> some View {
        HStack(alignment: .center, spacing: 16) {
            Label(headline, systemImage: Kettlebell.isAdjustable ? "slider.horizontal.3" : "hand.raised.fill")
                .font(.system(size: 24, weight: .bold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            PlateDiagram(weightIndex: weightIndex, compact: true)
        }
        .padding(14)
        .background(.orange.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.orange, lineWidth: 2))
    }

    private func amountText(_ item: SessionItem) -> String {
        item.reps.map { "\($0) reps" } ?? "\(item.seconds ?? 0) s"
    }

    /// "Set 2 of 3", or "Extra set" for the added set on a sore side.
    private func setText(_ step: SessionStep, _ item: SessionItem) -> String {
        step.set > item.sets ? "Extra set" : "Set \(step.set) of \(item.sets)"
    }

    /// One cue at a time in big type, rotating through the exercise's cues.
    private func currentCue(_ exercise: Exercise) -> String? {
        guard !exercise.cues.isEmpty else { return nil }
        let elapsed = max(now.timeIntervalSince(stepStart), 0)
        return exercise.cues[Int(elapsed / Self.cueSeconds) % exercise.cues.count]
    }

    // MARK: Countdown

    private var isPaused: Bool { pausedRemaining != nil }

    private var remaining: TimeInterval {
        if let pausedRemaining { return pausedRemaining }
        guard let deadline else { return 0 }
        return max(deadline.timeIntervalSince(now), 0)
    }

    private var remainingSeconds: Int { Int(remaining.rounded(.up)) }

    private var ringFraction: Double { countTotal > 0 ? min(remaining / countTotal, 1) : 0 }

    private var ringTint: Color {
        if isPaused { return .gray }
        switch phase {
        case .rest: return .cyan
        case .getReady: return .yellow
        case .work, .dial: return .orange
        }
    }

    private func ringCaption(_ item: SessionItem) -> String {
        if isPaused { return "Paused" }
        switch phase {
        case .getReady: return "Get ready"
        case .work: return item.seconds != nil ? "Time left" : "Steady reps"
        case .rest, .dial: return ""
        }
    }

    private func startCountdown(_ seconds: TimeInterval) {
        now = Date()
        countTotal = max(seconds, 1)
        pausedRemaining = nil
        deadline = now.addingTimeInterval(seconds)
    }

    private func clearCountdown() {
        deadline = nil
        pausedRemaining = nil
    }

    private func togglePause() {
        guard stage == .active else { return }
        if let left = pausedRemaining {
            now = Date()
            deadline = now.addingTimeInterval(left)
            pausedRemaining = nil
        } else if let deadline {
            pausedRemaining = max(deadline.timeIntervalSince(Date()), 0)
            self.deadline = nil
        }
    }

    /// Tempo for rep sets: 3 s a rep, 2 s for the swing. A per-side set counts one side.
    private func repSeconds(_ item: SessionItem) -> TimeInterval {
        TimeInterval(item.reps ?? 0) * (item.exerciseID == Library.swing.id ? 2 : 3)
    }

    // MARK: Summary

    private struct Summary {
        var sets = 0
        var reps = 0
        var heldSeconds = 0
        var pounds = 0.0
    }

    private var summary: Summary {
        var s = Summary()
        for item in session.items {
            let sideSets = item.sideSets.count
            s.sets += item.sets
            if let reps = item.reps {
                let total = sideSets * reps
                s.reps += total
                if let w = item.weightIndex { s.pounds += Double(total) * Kettlebell.weight(usedWeights[item.exerciseID] ?? w) }
            }
            if let seconds = item.seconds { s.heldSeconds += sideSets * seconds }
        }
        return s
    }

    private var elapsedMinutes: Int {
        let seconds = (endedAt ?? now).timeIntervalSince(startedAt)
        return max(1, Int((seconds / 60).rounded()))
    }

    // MARK: Finish

    private var rate: some View {
        let s = summary
        return VStack(spacing: 24) {
            Text("Nice work.").font(.system(size: 72, weight: .bold))
            Text("\(session.title) is done.").font(.system(size: 24)).foregroundStyle(softText)

            HStack(spacing: 18) {
                statCard("\(s.sets)", s.sets == 1 ? "set" : "sets")
                if s.reps > 0 { statCard("\(s.reps)", "reps") }
                if s.pounds > 0 { statCard(Int(s.pounds.rounded()).formatted(), "\(Kettlebell.unit.rawValue) moved") }
                if s.heldSeconds > 0 { statCard("\(s.heldSeconds)", "seconds held") }
                statCard("\(elapsedMinutes)", elapsedMinutes == 1 ? "minute" : "minutes")
            }

            if !ratedItems.isEmpty { moveFeedback }

            addAnother

            Button {
                finish(.done(ratedItems.compactMap { feedback[$0.exerciseID] }, weights: changedWeights, added: extraItems))
            } label: {
                Text("Done").font(.system(size: 24, weight: .bold)).frame(width: 240, height: 60)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var changedWeights: [String: Int] {
        usedWeights.filter { id, w in session.items.first { $0.exerciseID == id }?.weightIndex != w }
    }

    /// One more move that works what this session didn't, from the ones you know, at your progression amount.
    private var suggestion: SessionItem? { Store.current?.suggestedExtra(after: session) }

    /// Moves you can add by hand: the library minus the ones you switched off and the ones already in this session.
    private var addable: [(ExerciseCategory, [Exercise])] {
        let inSession = Set(session.items.map(\.exerciseID))
        let moves = Library.all.filter { !inSession.contains($0.id) && !Program.settings.excluded.contains($0.id) }
        return ExerciseCategory.allCases.compactMap { c in
            let list = moves.filter { $0.category == c }.sorted { $0.name < $1.name }
            return list.isEmpty ? nil : (c, list)
        }
    }

    /// "Want one more?": the suggested move, or any other from the library. It runs as guided sets, then you're back here.
    private var addAnother: some View {
        HStack(spacing: 14) {
            Text("Want one more?").font(.system(size: 20, weight: .semibold))
            if let item = suggestion {
                Button { addExtra(item) } label: {
                    Text("Add \(item.exercise.name) · \(item.amountText)" + (item.weightIndex.map { " @ \(Kettlebell.label($0))" } ?? ""))
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .frame(height: 40)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white.opacity(0.14))
            }
            Menu {
                ForEach(addable, id: \.0) { category, moves in
                    Section(category.rawValue) {
                        ForEach(moves) { e in
                            Button(e.name) { addExtra(Program.extraItem(e, progress: Store.current?.progress ?? [:])) }
                        }
                    }
                }
            } label: {
                Text(suggestion == nil ? "Pick an exercise" : "Pick another").font(.system(size: 18))
            }
            .menuStyle(.button)
            .fixedSize()
            .controlSize(.large)
        }
    }

    /// Appends a move and runs its sets now; finishing them comes back to this screen with your ratings kept.
    private func addExtra(_ item: SessionItem) {
        let first = steps.count
        extraItems.append(item)
        stage = .active
        stepIndex = first
        endedAt = nil
        enterStep()
    }

    /// Moves you rate at the end: everything but stretches and mobility drills.
    private var ratedItems: [SessionItem] { session.items.filter { $0.exercise.kind != .mobility } }

    /// One row per move: the weight you used, how it felt, and (too easy or too hard) what changes next time.
    private var moveFeedback: some View {
        VStack(spacing: 14) {
            Text("How did each move feel?").font(.system(size: 26, weight: .semibold))
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 14) {
                GridRow {
                    Text("Move")
                    Text("Weight you used")
                    Text("How it felt")
                    Text("Next time")
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(softText)
                ForEach(ratedItems) { item in
                    GridRow {
                        Text(item.exercise.name).font(.system(size: 20)).frame(width: 280, alignment: .leading)
                        weightPicker(item)
                        HStack(spacing: 8) {
                            ForEach(ExerciseProgress.Rating.allCases, id: \.self) { r in
                                choice(r.label, selected: feedback[item.exerciseID]?.rating == r) { setRating(item, r) }
                            }
                        }
                        nextTime(item)
                    }
                }
            }
            Text("Too easy or too hard? Pick what changes next time: the weight, the reps or both. Moves you don't rate stay the same. Used a different weight? Set it so your log and progression stay right.")
                .font(.system(size: 16))
                .foregroundStyle(softText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 900)
        }
    }

    @ViewBuilder
    private func weightPicker(_ item: SessionItem) -> some View {
        if let planned = item.weightIndex {
            Picker("Weight for \(item.exercise.name)", selection: Binding(
                get: { usedWeights[item.exerciseID] ?? planned },
                set: { usedWeights[item.exerciseID] = $0 }
            )) {
                ForEach(0...Kettlebell.maxIndex, id: \.self) { i in
                    Text(Kettlebell.label(i) + (i == planned ? " (planned)" : "")).tag(i)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 190)
            .controlSize(.large)
        } else {
            Text("Bodyweight").font(.system(size: 18)).foregroundStyle(softText).frame(width: 190, alignment: .leading)
        }
    }

    /// Too easy or too hard: more/less weight, reps (or time) or both. A move without a bell only changes its reps.
    @ViewBuilder
    private func nextTime(_ item: SessionItem) -> some View {
        let id = item.exerciseID
        let timed = item.seconds != nil
        if let f = feedback[id], f.rating != .right {
            let up = f.rating == .tooEasy
            if item.weightIndex != nil {
                HStack(spacing: 8) {
                    ForEach(MoveFeedback.Change.allCases, id: \.self) { c in
                        choice(MoveFeedback.label(c, up: up, timed: timed), selected: f.change == c) { feedback[id]?.change = c }
                    }
                }
            } else {
                Text(MoveFeedback.label(.reps, up: up, timed: timed)).font(.system(size: 18)).frame(width: 368, alignment: .leading)
            }
        } else {
            Text(feedback[id] == nil ? "" : "Same").font(.system(size: 18)).foregroundStyle(softText).frame(width: 368, alignment: .leading)
        }
    }

    /// Picks a rating; tapping the selected one clears it. Too easy or too hard starts on changing the reps.
    private func setRating(_ item: SessionItem, _ r: ExerciseProgress.Rating) {
        let id = item.exerciseID
        if feedback[id]?.rating == r { feedback[id] = nil; return }
        feedback[id] = MoveFeedback(exerciseID: id, rating: r, change: r == .right ? nil : (feedback[id]?.change ?? .reps))
    }

    private func choice(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.system(size: 18, weight: .semibold)).foregroundStyle(.white).frame(width: 112, height: 40)
        }
        .buttonStyle(.borderedProminent)
        .tint(selected ? .orange : .white.opacity(0.14))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func statCard(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 56, weight: .bold).monospacedDigit())
            Text(label).font(.system(size: 18)).foregroundStyle(softText)
        }
        .frame(minWidth: 150)
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Flow

    private func begin() {
        stage = .active
        stepIndex = 0
        startedAt = Date()
        endedAt = nil
        enterStep()
    }

    /// First step of an exercise (for a per-side one, its first side).
    private func isIntro(_ step: SessionStep) -> Bool { step.first }

    /// The dial index to set before this step, when it is the first set of a bell item whose weight differs from the previous bell item's.
    private func dialChange(at index: Int) -> Int? {
        guard steps.indices.contains(index) else { return nil }
        let step = steps[index]
        guard isIntro(step), let weight = session.items[step.itemIndex].weightIndex else { return nil }
        let previous = session.items[..<step.itemIndex].last { $0.weightIndex != nil }?.weightIndex
        return previous == weight ? nil : weight
    }

    /// Announces the step and starts its lead-in, or waits for the dial change first.
    private func enterStep() {
        let step = steps[stepIndex]
        let item = session.items[step.itemIndex]
        let exercise = item.exercise
        stepStart = Date()
        now = stepStart
        showDetails = false
        clearCountdown()

        let amount = item.reps.map { "\($0) reps" } ?? "\(item.seconds ?? 0) seconds"
        let side = step.side.map { ", \($0.label.lowercased()) side" } ?? ""
        let dial = dialChange(at: stepIndex)
        var parts: [String] = []
        if let dial { parts.append(Kettlebell.setUpText(dial)) }
        if isIntro(step) {
            parts.append("\(exercise.name). \(amount)\(side)")
            if item.seconds == nil, let cue = exercise.cues.first { parts.append(cue) }
        } else {
            parts.append("Set \(step.set)\(side). \(amount)")
        }
        if dial != nil {
            parts.append("Press space when it's set")
        } else if item.seconds != nil {
            parts.append("Get ready")
        }
        Speech.shared.say(parts.joined(separator: ". "))

        if dial != nil {
            phase = .dial
        } else {
            beginGetReady()
        }
    }

    private func beginGetReady() {
        phase = .getReady
        startCountdown(Self.getReadySeconds)
    }

    private func startWork() {
        let step = steps[stepIndex]
        let item = session.items[step.itemIndex]
        phase = .work
        if let seconds = item.seconds {
            startCountdown(TimeInterval(seconds))
            Speech.shared.say("Go")
        } else {
            startCountdown(repSeconds(item))
            // The first set's spoken intro can still be playing; don't cut it off.
            if !isIntro(step) { Speech.shared.say("Go") }
        }
    }

    /// Space and Return: confirm the dial, start now, finish the set early, or skip rest.
    private func primaryAction() {
        guard stage == .active else { return }
        switch phase {
        case .dial: beginGetReady()
        case .getReady: startWork()
        case .work: completeStep()
        case .rest: endRest()
        }
    }

    private func completeStep() {
        clearCountdown()
        guard stepIndex + 1 < steps.count else {
            Speech.shared.say("Done. Nice work.")
            endedAt = Date()
            stage = .rate
            return
        }
        let current = steps[stepIndex]
        let next = steps[stepIndex + 1]
        let item = session.items[current.itemIndex]
        let rest: Int
        if next.itemIndex == current.itemIndex && next.set == current.set {
            rest = 5 // switching sides
        } else if next.itemIndex != current.itemIndex {
            rest = 20
        } else {
            rest = item.restSeconds
        }
        phase = .rest
        startCountdown(TimeInterval(rest))
        Speech.shared.say(rest <= 5 ? "Switch sides" : "Rest \(rest) seconds")
    }

    private func endRest() {
        guard stepIndex + 1 < steps.count else { return }
        stepIndex += 1
        enterStep()
    }

    private func tick(_ date: Date) {
        now = date
        guard stage == .active, let deadline, date >= deadline else { return }
        switch phase {
        case .rest:
            endRest()
        case .getReady:
            startWork()
        case .work:
            if session.items[steps[stepIndex].itemIndex].seconds != nil { Speech.shared.say("Time") }
            completeStep()
        case .dial:
            break
        }
    }
}

/// Circular countdown with the seconds left in the centre.
private struct CountdownRing: View {
    let fraction: Double
    let seconds: Int
    let tint: Color
    let size: CGFloat

    var body: some View {
        let line = size * 0.08
        ZStack {
            Circle().stroke(Color.white.opacity(0.14), lineWidth: line)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: fraction)
            Text("\(seconds)")
                .font(.system(size: size * 0.4, weight: .bold).monospacedDigit())
        }
        .frame(width: size, height: size)
    }
}

/// Step progress, 8 pt thick so it reads from across the room.
private struct ThickProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule().fill(Color.orange).frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 8)
    }
}
