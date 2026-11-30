import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store()
    lazy var scheduler = Scheduler(store: store)
    private let overlay = OverlayController()
    private var debugWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular) // in the Dock and ⌘-Tab; clicking the Dock icon opens the dashboard
        scheduler.present = { [weak self] slot in self?.present(slot) }
        overlay.onMinimizedChange = { [weak self] minimized in self?.scheduler.minimized = minimized }
        if CommandLine.arguments.contains("--dashboard") {
            // Debug: open the dashboard in a plain window (no scheduler).
            let w = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 1200, height: 860), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            w.title = "Kettlebell Coach"
            w.contentView = NSHostingView(rootView: DashboardView(store: store, scheduler: scheduler, startSlot: { _ in }, updateCheckIn: {}))
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            debugWindow = w
            return
        }

        // Debug: `KettlebellCoach --snack SA` opens that snack now (SA/SB/SC strength, K1/K2 skill, M1-M3 mobility;
        // add --swings for the week-3+ versions, --windowed for a normal window, --exercise ID for one move,
        // --checkin to fill in a throwaway check-in first and see the snack tailored). Nothing is saved.
        let args = CommandLine.arguments
        overlay.windowed = args.contains("--windowed")
        if let i = args.firstIndex(of: "--snack"), i + 1 < args.count {
            let code = args[i + 1]
            let show: (CheckIn?) -> Void = { [weak self] checkIn in
                guard let self else { return }
                var snacks = [Program.snack(code, swings: args.contains("--swings"), progress: store.progress)]
                if let e = args.firstIndex(of: "--exercise"), e + 1 < args.count {
                    snacks[0].items = [Program.mobility(Library.exercise(args[e + 1]), perSide: true)]
                }
                let notes = Tailor.apply(&snacks, checkIn: checkIn, history: store.checkIns, yesterday: [], seed: 0)
                let slot = Slot(index: 99, hour: Calendar.current.component(.hour, from: Date()), snack: snacks[0])
                overlay.show(slot: slot, notes: notes, snoozesLeft: Scheduler.maxSnoozes) { [weak self] _ in self?.overlay.close() }
            }
            // --pain lowerBack=2,thighs=3 [--energy low] [--nerve]: a scripted check-in.
            var scripted: CheckIn?
            if let p = args.firstIndex(of: "--pain"), p + 1 < args.count {
                var c = CheckIn(day: Store.dayKey(Date()))
                for pair in args[p + 1].split(separator: ",") {
                    let kv = pair.split(separator: "=")
                    if kv.count == 2 { c.pain[String(kv[0])] = Int(kv[1]) }
                }
                if let e = args.firstIndex(of: "--energy"), e + 1 < args.count { c.energy = Energy(rawValue: args[e + 1]) ?? .okay }
                c.nerve = args.contains("--nerve")
                scripted = c
            }
            if args.contains("--checkin") {
                overlay.showCheckIn(day: Store.dayKey(Date()), existing: scripted, recent: store.checkIns, finish: show)
            } else {
                show(scripted)
            }
            return
        }
        scheduler.start()
    }

    /// The first snack of a training day starts with the check-in, then shows the snack re-planned from it.
    private func present(_ slot: Slot) {
        let now = Date()
        guard store.checkIn(for: now) == nil else { return showSnack(slot) }
        overlay.showCheckIn(day: Store.dayKey(now), existing: nil, recent: store.checkIns) { [weak self] checkIn in
            guard let self else { return }
            store.saveCheckIn(checkIn)
            let tailored = store.slots(for: now).first { $0.index == slot.index } ?? slot
            showSnack(tailored)
        }
    }

    private func showSnack(_ slot: Slot) {
        let now = Date()
        overlay.show(slot: slot, notes: store.plan(for: now).notes, snoozesLeft: scheduler.snoozesLeft(slot)) { [weak self] outcome in
            guard let self else { return }
            switch outcome {
            case .done(let rating): store.log(.done, slot: slot, on: Date(), rating: rating)
            case .skipped(let reason): store.log(.skipped, slot: slot, on: Date(), reason: reason)
            case .snoozed: scheduler.snooze(slot)
            }
            scheduler.dismissed()
        }
    }

    /// `open -a KettlebellCoach` (or double-clicking the app) brings up the dashboard.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openDashboard()
        return false
    }

    private var dashboard: NSWindow?

    func openDashboard() {
        if dashboard == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1200, height: 860), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = "Kettlebell Coach"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: DashboardView(store: store, scheduler: scheduler, startSlot: startSlot, updateCheckIn: updateCheckIn))
            w.center()
            dashboard = w
        }
        dashboard?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func startSlot(_ slot: Slot) {
        scheduler.start(slot)
    }

    func restoreOverlay() {
        overlay.restore()
    }

    /// From the menu: change today's check-in (pain can change during the day). Re-plans the rest of the day.
    func updateCheckIn() {
        guard !scheduler.overlayVisible else { return }
        let now = Date()
        scheduler.presentedSlot = -1
        overlay.showCheckIn(day: Store.dayKey(now), existing: store.checkIn(for: now), recent: store.checkIns.filter { $0.day != Store.dayKey(now) }) { [weak self] checkIn in
            self?.store.saveCheckIn(checkIn)
            self?.scheduler.dismissed()
        }
    }
}

@main
struct KettlebellCoachApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuView(store: delegate.store, scheduler: delegate.scheduler, updateCheckIn: delegate.updateCheckIn, restore: delegate.restoreOverlay, openDashboard: delegate.openDashboard)
        } label: {
            MenuLabel(store: delegate.store)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuLabel: View {
    let store: Store

    var body: some View {
        let streak = store.streak()
        Image(systemName: "dumbbell.fill")
        Text(streak > 0 ? "\(streak)" : "")
    }
}
