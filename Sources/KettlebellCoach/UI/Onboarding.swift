import AppKit
import SwiftUI

/// The first-run setup window: welcome, notifications, your kettlebell, your hours, done. It shows once on a new
/// install (`Store.onboardingDone`), and `--onboarding [--step N]` shows it any time as a dry run that saves nothing.
final class OnboardingController: NSObject, NSWindowDelegate {
    static let size = NSSize(width: 900, height: 640)

    private var window: NSWindow?
    private let finished: () -> Void
    private var didFinish = false
    var isOpen: Bool { window != nil }

    /// `trySession` opens the one-minute trial; `finished` runs once when the window goes away, however it closes.
    init(store: Store, dryRun: Bool, step: Int, trySession: @escaping () -> Void, finished: @escaping () -> Void) {
        self.finished = finished
        super.init()
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        w.title = "Set up Kettlebell Buddy"
        w.isReleasedWhenClosed = false
        w.backgroundColor = NSColor(Theme.ground)
        w.appearance = NSAppearance(named: .aqua)
        w.delegate = self
        w.contentView = NSHostingView(rootView: OnboardingView(store: store, dryRun: dryRun, step: step) { [weak self] trial in
            if trial { trySession() }
            self?.window?.close()
        })
        w.center()
        window = w
    }

    func show() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        window?.delegate = nil
        window = nil
        guard !didFinish else { return }
        didFinish = true
        finished()
    }
}

private struct OnboardingView: View {
    let store: Store
    let dryRun: Bool
    /// Closes the window; true = start the one-minute trial session first.
    let finish: (Bool) -> Void

    @State private var step: Int
    @State private var notifications = Notifications.unknown

    private enum Notifications: Equatable {
        case unknown, asking, on, off, unavailable, dryRun
    }

    private static let steps = ["welcome", "notifications", "your kettlebell", "your hours", "done"]
    private static let dayOrder = [2, 3, 4, 5, 6, 7, 1]
    private static let dayNames = [1: "Sunday", 2: "Monday", 3: "Tuesday", 4: "Wednesday", 5: "Thursday", 6: "Friday", 7: "Saturday"]

    init(store: Store, dryRun: Bool, step: Int, finish: @escaping (Bool) -> Void) {
        self.store = store
        self.dryRun = dryRun
        self.finish = finish
        _step = State(initialValue: min(max(step, 1), Self.steps.count) - 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(Theme.hair).frame(height: 1)
            ZStack(alignment: .leading) {
                switch step {
                case 0: welcome
                case 1: notificationsStep
                case 2: bellStep
                case 3: hoursStep
                default: doneStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 64)
            Rectangle().fill(Theme.hair).frame(height: 1)
            footer
        }
        .frame(width: OnboardingController.size.width, height: OnboardingController.size.height)
        .themeGround()
        .onChange(of: store.settings) { _, s in
            if dryRun { Self.log("settings not saved: \(Self.describe(s))") }
        }
        .onChange(of: step) { _, new in if new == Self.steps.count - 1 { store.completeOnboarding() } }
        .onAppear {
            if step == Self.steps.count - 1 { store.completeOnboarding() }
            Notifier.shared.configure()
            Notifier.shared.answer { answer in
                if let answer { notifications = answer ? .on : .off }
            }
        }
    }

    // MARK: Chrome

    private var header: some View {
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0..<Self.steps.count, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(i == step ? Theme.signal : i < step ? Theme.ink : Theme.hair)
                        .frame(width: 12, height: 12)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(step + 1) of \(Self.steps.count)")
            Caps("\(step + 1) / \(Self.steps.count)  ·  \(Self.steps[step])")
            Spacer()
            if dryRun { Caps("dry run: nothing is saved", color: Theme.ink) }
        }
        .padding(.horizontal, 64)
        .frame(height: 64)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if step > 0 {
                Button("back") { step -= 1 }
                    .buttonStyle(KeyStyle(tone: .plain, minWidth: 90))
            }
            Spacer()
            footerKeys
        }
        .padding(.horizontal, 64)
        .frame(height: 96)
    }

    @ViewBuilder private var footerKeys: some View {
        switch step {
        case 0:
            Button("set it up") { step = 1 }
                .buttonStyle(KeyStyle(tone: .signal, minWidth: 160))
                .keyboardShortcut(.defaultAction)
        case 1:
            if notifications == .unknown || notifications == .asking {
                Button("skip") { step = 2 }
                    .buttonStyle(KeyStyle(tone: .plain, minWidth: 90))
                Button("allow notifications") { allowNotifications() }
                    .buttonStyle(KeyStyle(tone: .signal, minWidth: 220))
                    .disabled(notifications == .asking)
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("next") { step = 2 }
                    .buttonStyle(KeyStyle(tone: .signal, minWidth: 160))
                    .keyboardShortcut(.defaultAction)
            }
        case 2:
            Button("next") { step = 3 }
                .buttonStyle(KeyStyle(tone: .signal, minWidth: 160))
                .keyboardShortcut(.defaultAction)
        case 3:
            Button("next") { step = 4 }
                .buttonStyle(KeyStyle(tone: .signal, minWidth: 160))
                .keyboardShortcut(.defaultAction)
                .disabled(store.settings.trainingDays.isEmpty)
        default:
            Button("wait for my first reminder") { finish(false) }
                .buttonStyle(KeyStyle(tone: .plain, minWidth: 90))
            Button("try a 1-minute session now") { finish(true) }
                .buttonStyle(KeyStyle(tone: .signal, minWidth: 160))
                .keyboardShortcut(.defaultAction)
        }
    }

    private func headline(_ text: String) -> some View {
        Text(text)
            .font(Theme.font(44, .light))
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func body(_ text: String) -> some View {
        Text(text)
            .font(Theme.font(19))
            .foregroundStyle(Theme.soft)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: 1 welcome

    private var welcome: some View {
        let defaults = Settings()
        return VStack(alignment: .leading, spacing: 22) {
            headline("five minutes of kettlebell, every hour you're at your desk.")
            body("next: three quick questions (notifications, your kettlebell, your hours), about a minute in all. you can change every answer later in plan & settings.")
            VStack(alignment: .leading, spacing: 8) {
                Caps("until you change it", color: Theme.screenSoft)
                Text("every \(Self.interval(defaults.intervalMinutes)), \(Settings.timeText(defaults.startMinute)) to \(Settings.timeText(defaults.endMinute))")
                    .font(Theme.font(30, .light))
                Caps("weekdays  ·  a session takes 2 to 5 min", color: Theme.screenSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .displayPanel(padding: 24)
            .padding(.top, 6)
        }
        .frame(maxWidth: 772)
    }

    // MARK: 2 notifications

    private var notificationsStep: some View {
        VStack(alignment: .leading, spacing: 22) {
            headline("a reminder comes first.")
            body("when a session is due, a notification tells you. if you leave notifications off, the session window opens on its own instead.")
            VStack(alignment: .leading, spacing: 10) {
                Caps("notifications", color: Theme.screenSoft)
                Text(notificationTitle).font(Theme.font(34, .light))
                Text(notificationDetail)
                    .font(Theme.font(16))
                    .foregroundStyle(Theme.screenSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 130, alignment: .leading)
            .displayPanel(padding: 24)
            .accessibilityElement(children: .combine)
            if notifications == .off {
                Button("open system settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                }
                .buttonStyle(KeyStyle(tone: .plain, minWidth: 200))
            }
        }
        .frame(maxWidth: 772)
    }

    private var notificationTitle: String {
        switch notifications {
        case .unknown: "not asked yet"
        case .asking: "waiting for your answer…"
        case .on: "on"
        case .off: "off"
        case .unavailable: "not available here"
        case .dryRun: "dry run: not asked"
        }
    }

    private var notificationDetail: String {
        switch notifications {
        case .unknown: "macOS will ask once. you can change it later in System Settings › Notifications."
        case .asking: "answer the macOS prompt."
        case .on: "reminders will appear as notifications, with start now and snooze buttons."
        case .off: "sessions will open their window instead. turn notifications on any time in System Settings › Notifications."
        case .unavailable: "this build can't show notifications, so sessions open their window instead."
        case .dryRun: "a real run asks macOS here. nothing was requested."
        }
    }

    private func allowNotifications() {
        if dryRun {
            Self.log("would ask macOS for notification permission")
            notifications = .dryRun
        } else if !Notifier.shared.canAsk {
            notifications = .unavailable
        } else {
            notifications = .asking
            Notifier.shared.requestPermission { notifications = $0 ? .on : .off }
        }
    }

    // MARK: 3 your kettlebell

    private var bellStep: some View {
        let equipment = store.settings.equipment
        return VStack(alignment: .leading, spacing: 22) {
            headline("which kettlebell do you have?")
            HStack(spacing: 14) {
                choiceKey("adjustable bell", detail: "Yes4All, 7.8 to 40 lb", on: equipment.kind == .adjustable) {
                    store.updateSettings { $0.equipment.kind = .adjustable }
                }
                choiceKey("separate bells", detail: "any set, in lb or kg", on: equipment.kind == .separate) {
                    store.updateSettings { $0.equipment.kind = .separate }
                }
            }
            if equipment.kind == .separate {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Caps("unit")
                        ForEach(Equipment.Unit.allCases, id: \.self) { unit in
                            let on = equipment.unit == unit
                            Button(unit.rawValue) { store.updateSettings { $0.equipment.convert(to: unit) } }
                                .buttonStyle(KeyStyle(tone: on ? .ink : .plain, radius: 10, minWidth: 44, minHeight: 36))
                                .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    BellPicker(store: store)
                }
                .card(padding: 20)
                Text(equipment.bells.isEmpty
                     ? "pick at least one bell. until then the app uses the adjustable bell's weights."
                     : "sessions tell you which bell to pick up, and progression steps up to your next heavier bell.")
                    .font(Theme.font(16))
                    .foregroundStyle(Theme.soft)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                body("sessions tell you which plates to keep on the bell. you can switch to separate bells any time in plan & settings.")
            }
        }
        .frame(maxWidth: 772)
    }

    private func choiceKey(_ title: String, detail: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.font(20, .medium))
                Text(detail).font(Theme.font(15)).foregroundStyle(on ? Theme.screenSoft : Theme.soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
            .overlay(alignment: .topTrailing) { if on { led } }
        }
        .buttonStyle(KeyStyle(tone: on ? .ink : .plain, minHeight: 72))
        .accessibilityLabel("\(title), \(detail)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The small orange lamp on a key that is on.
    private var led: some View {
        Circle().fill(Theme.signal).frame(width: 8, height: 8).padding(.top, 2)
    }

    // MARK: 4 your hours

    private var hoursStep: some View {
        let s = store.settings
        return VStack(alignment: .leading, spacing: 22) {
            headline("when are you at your desk?")
            VStack(alignment: .leading, spacing: 10) {
                Caps("days")
                HStack(spacing: 10) {
                    ForEach(Self.dayOrder, id: \.self) { d in
                        let on = s.trainingDays.contains(d)
                        Button { toggleDay(d) } label: {
                            Text(Settings.weekdayNames[d - 1].lowercased())
                                .frame(maxWidth: .infinity)
                                .overlay(alignment: .topTrailing) { if on { led.offset(x: 10, y: -8) } }
                        }
                        .buttonStyle(KeyStyle(tone: on ? .ink : .plain, radius: 12, minHeight: 52))
                        .accessibilityLabel(Self.dayNames[d] ?? "")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            HStack(alignment: .top, spacing: 0) {
                stepper("from", value: Settings.timeText(s.startMinute), less: { moveStart(-60) }, more: { moveStart(60) })
                Rectangle().fill(Theme.screenRule).frame(width: 1, height: 130)
                stepper("until", value: Settings.timeText(s.endMinute), less: { moveEnd(-60) }, more: { moveEnd(60) })
                Rectangle().fill(Theme.screenRule).frame(width: 1, height: 130)
                stepper("every", value: s.intervalMinutes == 60 ? "1 hour" : Self.interval(s.intervalMinutes), less: { moveInterval(-1) }, more: { moveInterval(1) })
            }
            .displayPanel(padding: 20)
            Text(summaryLine(s))
                .font(Theme.font(16))
                .foregroundStyle(Theme.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 772)
    }

    private func stepper(_ label: String, value: String, less: @escaping () -> Void, more: @escaping () -> Void) -> some View {
        VStack(spacing: 14) {
            Caps(label, color: Theme.screenSoft)
            Text(value).font(Theme.font(34, .light)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 10) {
                Button(action: less) { Image(systemName: "minus") }
                    .buttonStyle(KeyStyle(tone: .plain, radius: 10, minWidth: 44, minHeight: 36))
                    .accessibilityLabel("\(label), less")
                Button(action: more) { Image(systemName: "plus") }
                    .buttonStyle(KeyStyle(tone: .plain, radius: 10, minWidth: 44, minHeight: 36))
                    .accessibilityLabel("\(label), more")
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private func summaryLine(_ s: Settings) -> String {
        if s.trainingDays.isEmpty { return "pick at least one day." }
        let times = s.slotTimes
        let shown = times.count > 5 ? times.prefix(4).map(Settings.timeText).joined(separator: ", ") + " … " + Settings.timeText(times.last!) : times.map(Settings.timeText).joined(separator: ", ")
        return "\(times.count) session\(times.count == 1 ? "" : "s") a day: \(shown)."
    }

    private func toggleDay(_ d: Int) {
        store.updateSettings { if $0.trainingDays.contains(d) { $0.trainingDays.remove(d) } else { $0.trainingDays.insert(d) } }
    }

    private func moveStart(_ delta: Int) {
        store.updateSettings {
            $0.startMinute = min(max($0.startMinute + delta, 5 * 60), 22 * 60)
            $0.endMinute = max($0.endMinute, $0.startMinute + 60)
        }
    }

    private func moveEnd(_ delta: Int) {
        store.updateSettings { $0.endMinute = min(max($0.endMinute + delta, $0.startMinute + 60), 23 * 60) }
    }

    private func moveInterval(_ delta: Int) {
        let all = Settings.intervals
        let i = all.firstIndex(of: store.settings.intervalMinutes) ?? all.firstIndex(of: 60)!
        store.updateSettings { $0.intervalMinutes = all[min(max(i + delta, 0), all.count - 1)] }
    }

    // MARK: 5 done

    private var doneStep: some View {
        let s = store.settings
        return VStack(alignment: .leading, spacing: 22) {
            headline("you're set.")
            VStack(spacing: 0) {
                summaryRow("reminders", reminderSummary(s))
                Rectangle().fill(Theme.hair).frame(height: 1)
                summaryRow("days", s.trainingDays.isEmpty ? "none" : Self.dayOrder.filter { s.trainingDays.contains($0) }.map { Settings.weekdayNames[$0 - 1].lowercased() }.joined(separator: " "))
                Rectangle().fill(Theme.hair).frame(height: 1)
                summaryRow("kettlebell", bellSummary(s.equipment))
                Rectangle().fill(Theme.hair).frame(height: 1)
                summaryRow("notifications", notificationSummary)
                Rectangle().fill(Theme.hair).frame(height: 1)
                summaryRow("next reminder", Self.nextReminder(s))
            }
            .card(padding: 8)
            body("the trial is one move, a chin tuck, about a minute. it isn't logged. everything here lives in plan & settings if you change your mind.")
        }
        .frame(maxWidth: 772)
    }

    private func summaryRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Caps(label).frame(width: 150, alignment: .leading)
            Text(value).font(Theme.font(18)).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }

    private func reminderSummary(_ s: Settings) -> String {
        "every \(Self.interval(s.intervalMinutes)), \(Settings.timeText(s.startMinute)) to \(Settings.timeText(s.endMinute))"
    }

    private func bellSummary(_ e: Equipment) -> String {
        switch e.kind {
        case .adjustable: "adjustable bell"
        case .separate:
            e.bells.isEmpty ? "separate bells (none picked yet)" : e.bells.sorted().map { BellPicker.format($0, e.unit) }.joined(separator: ", ")
        }
    }

    private var notificationSummary: String {
        switch notifications {
        case .on: "on"
        case .off, .unavailable: "off, the session window opens instead"
        case .dryRun: "dry run: not asked"
        case .unknown, .asking: "not asked, the session window opens instead"
        }
    }

    /// "today 3:00 PM" or "mon 9:00 AM": the first reminder after now on a day with sessions.
    private static func nextReminder(_ s: Settings, now: Date = Date()) -> String {
        guard !s.trainingDays.isEmpty, !s.slotTimes.isEmpty else { return "none, add a day" }
        let cal = Calendar.current
        let minute = cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now)
        for offset in 0...7 {
            guard let day = cal.date(byAdding: .day, value: offset, to: now),
                  s.trainingDays.contains(cal.component(.weekday, from: day)) else { continue }
            guard let time = s.slotTimes.first(where: { offset > 0 || $0 > minute }) else { continue }
            let name = offset == 0 ? "today" : offset == 1 ? "tomorrow" : Settings.weekdayNames[cal.component(.weekday, from: day) - 1].lowercased()
            return "\(name) \(Settings.timeText(time))"
        }
        return "none"
    }

    private static func interval(_ minutes: Int) -> String {
        switch minutes {
        case 60: "hour"
        case 120: "2 hours"
        case 180: "3 hours"
        default: "\(minutes) min"
        }
    }

    private static func log(_ line: String) {
        print("[onboarding dry run] \(line)")
        fflush(stdout)
    }

    private static func describe(_ s: Settings) -> String {
        "days \(s.trainingDays.sorted()), \(Settings.timeText(s.startMinute))-\(Settings.timeText(s.endMinute)) every \(s.intervalMinutes) min, "
            + "bells \(s.equipment.kind.rawValue) \(s.equipment.bells) \(s.equipment.unit.rawValue)"
    }
}
