import Foundation
import Observation

/// Decides when the full-screen snack prompt appears: once per hourly slot on weekdays from 9 to 5,
/// held while the mic or camera is in use and shown 2 minutes after the call ends.
@Observable
final class Scheduler {
    static let snoozeMinutes = 15
    static let maxSnoozes = 2
    static let afterCallDelay: TimeInterval = 120

    let store: Store
    /// Called on the main thread when a snack should take over the screen.
    var present: ((Slot) -> Void)?
    /// Slot index on screen right now, so it isn't marked missed when the hour rolls over mid-snack.
    var presentedSlot: Int?
    var overlayVisible: Bool { presentedSlot != nil }

    private(set) var waitingForCall = false
    /// The open snack or check-in is minimized (it comes back on its own, or from the menu).
    var minimized = false
    private var lastInCall: Date?
    private var snoozes: [String: (count: Int, until: Date)] = [:]
    private var timer: Timer?

    init(store: Store) {
        self.store = store
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }
        tick()
    }

    private func key(_ slot: Slot, _ date: Date) -> String { "\(Store.dayKey(date))#\(slot.index)" }

    func snoozesLeft(_ slot: Slot, now: Date = Date()) -> Int {
        Self.maxSnoozes - (snoozes[key(slot, now)]?.count ?? 0)
    }

    func snooze(_ slot: Slot, now: Date = Date()) {
        let k = key(slot, now)
        let count = (snoozes[k]?.count ?? 0) + 1
        snoozes[k] = (count, now.addingTimeInterval(TimeInterval(Self.snoozeMinutes * 60)))
    }

    /// The slot due now: this hour's slot, if it isn't logged yet.
    func dueSlot(now: Date = Date()) -> Slot? {
        let hour = Calendar.current.component(.hour, from: now)
        guard let slot = store.slots(for: now).first(where: { $0.hour == hour }) else { return nil }
        return store.record(day: Store.dayKey(now), slot: slot.index) == nil ? slot : nil
    }

    /// Next slot today that hasn't been done or skipped, starting with the one due now.
    func nextOpenSlot(now: Date = Date()) -> Slot? {
        let hour = Calendar.current.component(.hour, from: now)
        let day = Store.dayKey(now)
        return store.slots(for: now).first { $0.hour >= hour && store.record(day: day, slot: $0.index) == nil }
    }

    func tick(now: Date = Date()) {
        markMissed(now: now)
        guard !overlayVisible, let slot = dueSlot(now: now) else {
            waitingForCall = false
            return
        }
        if let s = snoozes[key(slot, now)], s.until > now { return }

        if CallDetector.inCall() {
            lastInCall = now
            waitingForCall = true
            return
        }
        if let last = lastInCall, now.timeIntervalSince(last) < Self.afterCallDelay { return }
        waitingForCall = false
        show(slot)
    }

    /// Opens a snack right away from the menu: the one due now, or the next one today.
    func startNow(now: Date = Date()) {
        guard !overlayVisible, let slot = nextOpenSlot(now: now) else { return }
        show(slot)
    }

    /// Opens a specific snack from the dashboard.
    func start(_ slot: Slot) {
        guard !overlayVisible else { return }
        show(slot)
    }

    func dismissed() {
        presentedSlot = nil
    }

    private func show(_ slot: Slot) {
        presentedSlot = slot.index
        present?(slot)
    }

    private func markMissed(now: Date) {
        let hour = Calendar.current.component(.hour, from: now)
        for slot in store.slots(for: now) where slot.hour < hour && slot.index != presentedSlot {
            store.log(.missed, slot: slot, on: now)
        }
    }
}
