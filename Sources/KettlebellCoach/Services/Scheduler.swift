import Foundation
import Observation

/// Decides when a session reminder goes out, following your schedule (repeating or exact times) and reminder
/// style (notification, then window; notification only; or window). Reminders wait while the mic or camera is in
/// use and go out 2 minutes after the call ends. Each reminder goes out once: what happened to it is saved, so
/// restarting the app never repeats it.
@Observable
final class Scheduler {
    static let snoozeMinutes = 15
    static let maxSnoozes = 2
    static let afterCallDelay: TimeInterval = 120

    let store: Store
    /// Called on the main thread when a session window should open. The flag is true when you asked for it (menu,
    /// dashboard, a click on the notification) and false for a reminder, which shouldn't take focus.
    var present: ((Slot, Bool) -> Void)?
    /// Called when a new reminder replaces a session that's still minimized.
    var closeMinimized: (() -> Void)?
    /// Slot index on screen right now (or minimized), so it isn't marked missed while it's open.
    var presentedSlot: Int?
    var overlayVisible: Bool { presentedSlot != nil }

    private(set) var waitingForCall = false
    /// The open session or check-in is minimized in the Dock.
    var minimized = false
    private var lastInCall: Date?
    private var timer: Timer?

    init(store: Store) {
        self.store = store
    }

    /// `askForNotifications: false` on a new install, where the first-run setup asks for permission itself.
    func start(askForNotifications: Bool = true) {
        Notifier.shared.onStart = { [weak self] index in self?.startFromNotification(index) }
        Notifier.shared.onSnooze = { [weak self] index in self?.snoozeFromNotification(index) }
        Notifier.shared.setUp(askNow: askForNotifications)
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }
        tick()
    }

    private func key(_ index: Int, _ date: Date) -> String { "\(Store.dayKey(date))#\(index)" }

    private static func minuteOfDay(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    func snoozesLeft(_ slot: Slot, now: Date = Date()) -> Int {
        Self.maxSnoozes - (store.reminders[key(slot.index, now)]?.snoozes ?? 0)
    }

    /// Remind again in `snoozeMinutes`, as a fresh reminder.
    func snooze(_ slot: Slot, now: Date = Date()) {
        Notifier.shared.clear(slot.index, day: Store.dayKey(now))
        store.updateReminder(key(slot.index, now)) {
            $0.snoozes += 1
            $0.snoozedUntil = now.addingTimeInterval(TimeInterval(Self.snoozeMinutes * 60))
            $0.promptedAt = nil
            $0.windowOpened = false
        }
    }

    /// The slot due now: the one whose time has come and whose window hasn't passed, if it isn't logged yet.
    func dueSlot(now: Date = Date()) -> Slot? {
        let m = Self.minuteOfDay(now), settings = Program.settings, day = Store.dayKey(now)
        return store.slots(for: now).first {
            $0.minute <= m && m < settings.windowEnd($0.index) && store.record(day: day, slot: $0.index) == nil
        }
    }

    /// Next slot today that hasn't been done or skipped, starting with the one due now.
    func nextOpenSlot(now: Date = Date()) -> Slot? {
        let m = Self.minuteOfDay(now), settings = Program.settings, day = Store.dayKey(now)
        return store.slots(for: now).first { m < settings.windowEnd($0.index) && store.record(day: day, slot: $0.index) == nil }
    }

    /// Notifications when they can be shown; otherwise every style falls back to opening the window.
    private var style: ReminderStyle {
        Notifier.shared.usable ? Program.settings.reminderStyle : .window
    }

    func tick(now: Date = Date()) {
        markMissed(now: now)
        Notifier.shared.refresh()
        guard !Program.settings.isPaused(at: now), let slot = dueSlot(now: now) else {
            waitingForCall = false
            return
        }
        if overlayVisible {
            // The open session keeps the floor, unless it's minimized and a newer reminder is due.
            guard minimized, presentedSlot != slot.index else { return }
            closeMinimized?()
        }
        let k = key(slot.index, now)
        let state = store.reminders[k] ?? ReminderState()
        if let until = state.snoozedUntil, until > now { return }
        let style = style
        if let prompted = state.promptedAt {
            // Already reminded. Only "notification, then window" has a second step: the window after the grace time.
            let grace = TimeInterval(Program.settings.graceMinutes * 60)
            guard style == .notifyThenWindow, !state.windowOpened, now >= prompted.addingTimeInterval(grace) else { return }
        }

        if CallDetector.inCall() {
            lastInCall = now
            waitingForCall = true
            return
        }
        if let last = lastInCall, now.timeIntervalSince(last) < Self.afterCallDelay { return }
        waitingForCall = false

        let day = Store.dayKey(now)
        if style == .window || state.promptedAt != nil {
            Notifier.shared.clear(slot.index, day: day)
            store.updateReminder(k) { $0.promptedAt = $0.promptedAt ?? now; $0.windowOpened = true }
            show(slot, byYou: false)
        } else {
            store.updateReminder(k) { $0.promptedAt = now }
            Notifier.shared.notify(slot, day: day)
        }
    }

    /// Opens a session right away from the menu: the one due now, or the next one today.
    func startNow(now: Date = Date()) {
        guard !overlayVisible, let slot = nextOpenSlot(now: now) else { return }
        open(slot, now: now)
    }

    /// Opens a specific session from the dashboard (or a workout started by hand, index -1).
    func start(_ slot: Slot) {
        guard !overlayVisible else { return }
        open(slot, now: Date())
    }

    func dismissed() {
        presentedSlot = nil
    }

    private func startFromNotification(_ index: Int, now: Date = Date()) {
        guard let slot = store.slots(for: now).first(where: { $0.index == index }),
              store.record(day: Store.dayKey(now), slot: index) == nil else { return }
        if overlayVisible {
            guard minimized, presentedSlot != index else { return }
            closeMinimized?()
        }
        open(slot, now: now)
    }

    private func snoozeFromNotification(_ index: Int, now: Date = Date()) {
        guard let slot = store.slots(for: now).first(where: { $0.index == index }) else { return }
        if snoozesLeft(slot, now: now) > 0 { snooze(slot, now: now) } else { startFromNotification(index, now: now) }
    }

    private func open(_ slot: Slot, now: Date) {
        if slot.index >= 0 {
            Notifier.shared.clear(slot.index, day: Store.dayKey(now))
            store.updateReminder(key(slot.index, now)) { $0.promptedAt = $0.promptedAt ?? now; $0.windowOpened = true }
        }
        show(slot, byYou: true)
    }

    private func show(_ slot: Slot, byYou: Bool) {
        presentedSlot = slot.index
        present?(slot, byYou)
    }

    /// A slot whose window has passed without being done or skipped is missed, or skipped when reminders were paused.
    private func markMissed(now: Date) {
        let m = Self.minuteOfDay(now), settings = Program.settings, day = Store.dayKey(now)
        let paused = settings.isPaused(at: now)
        for slot in store.slots(for: now)
        where settings.windowEnd(slot.index) <= m && slot.index != presentedSlot && store.record(day: day, slot: slot.index) == nil {
            Notifier.shared.clear(slot.index, day: day)
            if paused {
                store.log(.skipped, slot: slot, on: now, reason: "Reminders paused")
            } else {
                store.log(.missed, slot: slot, on: now)
            }
        }
    }
}
