import AppKit
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    let store = Store()
    lazy var scheduler = Scheduler(store: store)
    private let overlay = OverlayController()
    private var debugWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Theme.registerFonts()
        // Tooling: `--render <id,id|all> <folder>` writes a pose contact sheet per exercise and quits.
        let args = CommandLine.arguments
        // Debug: `--bells kg:8,12,16` switches to those separate bells, like picking them in settings. This saves
        // (and remaps stored weights), so back up log.json first.
        if let i = args.firstIndex(of: "--bells"), i + 1 < args.count {
            let parts = args[i + 1].split(separator: ":")
            if parts.count == 2, let unit = Equipment.Unit(rawValue: String(parts[0])) {
                store.updateSettings {
                    $0.equipment = Equipment(kind: .separate, unit: unit, bells: parts[1].split(separator: ",").compactMap { Double($0) })
                }
            }
        }
        if let i = args.firstIndex(of: "--render"), i + 2 < args.count {
            let ids = args[i + 1] == "all" ? Library.all.map(\.id) : args[i + 1].split(separator: ",").map(String.init)
            let folder = URL(fileURLWithPath: args[i + 2])
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for id in ids {
                do { try PoseSheet.render(Library.exercise(id), to: folder.appendingPathComponent("\(id).png")) }
                catch { print("\(id): \(error)") }
            }
            exit(0)
        }
        // Tooling: `--export-web <data folder> <golden.json>` writes the web app's library and mannequin motion, plus
        // the parity fixtures `bun run parity` checks the web port against, then quits.
        if let i = args.firstIndex(of: "--export-web"), i + 2 < args.count {
            do { try WebExport.run(to: URL(fileURLWithPath: args[i + 1]), golden: URL(fileURLWithPath: args[i + 2])) } catch { print("Export failed: \(error)") }
            exit(0)
        }
        // Tooling: `--import-log <file>` merges another log.json (e.g. exported from the web app) into this log, then quits.
        if let i = args.firstIndex(of: "--import-log"), i + 1 < args.count {
            do {
                let s = try store.importLog(from: URL(fileURLWithPath: args[i + 1]))
                print("Merged \(s.sessions) sessions, \(s.checkIns) check-ins, \(s.workouts) workouts")
            } catch { print("Import failed: \(error)") }
            exit(0)
        }
        // Debug: `--update` checks GitHub and installs a newer release over this copy (even a make-install one), then quits.
        if args.contains("--update") {
            Task { @MainActor in
                do { print(try await Updater.shared.updateOnce().map { "Installed \($0)" } ?? "Up to date (\(Updater.shared.current))") }
                catch { print("Update failed: \(error.localizedDescription)") }
                exit(0)
            }
            return
        }
        // One copy only: launchd starts the app at login, and opening it from Finder or the Dock can start a
        // second process. A second copy asks the first to show its dashboard, then quits (no double prompts).
        let showDashboard = Notification.Name("com.petekincaid.kettlebellcoach.showDashboard")
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) {
            DistributedNotificationCenter.default().postNotificationName(showDashboard, object: nil, deliverImmediately: true)
            NSApp.terminate(nil)
            return
        }
        DistributedNotificationCenter.default().addObserver(forName: showDashboard, object: nil, queue: .main) { [weak self] _ in
            self?.openDashboard()
        }
        NSApp.setActivationPolicy(.regular) // in the Dock and ⌘-Tab; clicking the Dock icon opens the dashboard
        registerLoginItem()
        installMainMenu()
        // The SwiftUI App lifecycle builds its own main menu while it finishes launching, which can replace the one
        // set above. Setting it again on the next run-loop turn makes sure ours is the one that stays.
        DispatchQueue.main.async { [weak self] in self?.installMainMenu() }
        scheduler.present = { [weak self] slot, byYou in self?.present(slot, activate: byYou) }
        overlay.onMinimizedChange = { [weak self] minimized in self?.scheduler.minimized = minimized }
        scheduler.closeMinimized = { [weak self] in self?.closeOpenOverlay() }
        // Debug: `--onboarding [--step N]` shows the first-run setup as a dry run: no scheduler, nothing saved, no
        // notification request (what a real run would do is printed instead). Step 5 can still open the trial session.
        if let step = Self.onboardingDebugStep {
            showOnboarding(dryRun: true, step: step)
            return
        }
        if CommandLine.arguments.contains("--menu") {
            // Debug: the menu bar popover's content in a plain window.
            let w = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 400, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
            w.contentView = NSHostingView(rootView: MenuView(store: store, scheduler: scheduler, updateCheckIn: {}, restore: {}, openDashboard: {}, startWorkout: { _ in }))
            w.makeKeyAndOrderFront(nil)
            debugWindow = w
            return
        }
        if CommandLine.arguments.contains("--dashboard") {
            // Debug: open the dashboard in a plain window (no scheduler).
            let size = OverlayController.debugSize ?? NSSize(width: 1200, height: 860)
            let w = NSWindow(contentRect: NSRect(origin: NSPoint(x: 80, y: 80), size: size), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            w.title = "Kettlebell Buddy"
            w.contentView = NSHostingView(rootView: DashboardView(store: store, scheduler: scheduler, startSlot: { _ in }, startWorkout: { _ in }, startCustom: { _ in }, updateCheckIn: {}))
            w.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            debugWindow = w
            return
        }

        // Debug: `KettlebellCoach --session SA` opens that session now (SA/SB/SC strength, K1/K2 skill, M1-M3 mobility;
        // add --swings for the week-3+ versions, --exercise ID for one move, --checkin to fill in a throwaway
        // check-in first and see the session tailored). Nothing is saved.
        if let i = args.firstIndex(of: "--session"), i + 1 < args.count {
            let code = args[i + 1]
            let show: (CheckIn?) -> Void = { [weak self] checkIn in
                guard let self else { return }
                var sessions = [Program.session(code, swings: args.contains("--swings"), progress: store.progress)]
                if let e = args.firstIndex(of: "--exercise"), e + 1 < args.count {
                    let exercise = Library.exercise(args[e + 1])
                    sessions[0].items = [Program.mobility(exercise, perSide: exercise.perSide)]
                }
                let notes = Tailor.apply(&sessions, checkIn: checkIn, history: store.checkIns, yesterday: [], seed: 0)
                let slot = Slot(index: 99, minute: Slot.now(sessions[0]).minute, session: sessions[0])
                overlay.show(slot: slot, notes: notes, snoozesLeft: Scheduler.maxSnoozes) { [weak self] _ in self?.overlay.close() }
            }
            // --pain lowerBack=2,knees.left=3 [--energy low] [--nerve]: a scripted check-in (area.side for one side).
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
        // A new install is set up first (notifications, bells, hours); the scheduler starts when that window closes.
        if store.onboardingDone { startScheduler() } else { showOnboarding(dryRun: false, step: 1) }
        Updater.shared.busy = { [weak self] in self?.overlay.isOpen ?? false }
        Updater.shared.onUpdated = { Notifier.shared.post("Kettlebell Buddy updated to \($0)", "It installed itself; nothing to do.") }
        Updater.shared.start()
    }

    private var onboarding: OnboardingController?
    private var schedulerStarted = false

    /// `--onboarding` (with `--step N`, default 1).
    private static var onboardingDebugStep: Int? {
        let args = CommandLine.arguments
        guard args.contains("--onboarding") else { return nil }
        guard let i = args.firstIndex(of: "--step"), i + 1 < args.count, let n = Int(args[i + 1]) else { return 1 }
        return n
    }

    /// Starts the reminders once. Launches after the first-run setup ask for notification permission as before
    /// (a no-op once answered); the first run already asked, or the person skipped it.
    private func startScheduler() {
        guard !schedulerStarted else { return }
        schedulerStarted = true
        scheduler.start(askForNotifications: !firstRunSetUp)
    }

    private var firstRunSetUp = false

    private func showOnboarding(dryRun: Bool, step: Int) {
        firstRunSetUp = !dryRun
        let controller = OnboardingController(store: store, dryRun: dryRun, step: step, trySession: { [weak self] in self?.startTrial() }) { [weak self] in
            self?.onboarding = nil
            if !dryRun { self?.startScheduler() }
        }
        onboarding = controller
        controller.show()
    }

    /// The setup's "try a 1-minute session now": one real move (chin tuck) in the ordinary session window. It's
    /// outside the schedule and not logged: no record, no streak, no progression.
    private func startTrial() {
        closeOpenOverlay()
        let session = Session(id: "TRY", title: "Your first minute: neck reset", kind: .mobility, items: [Program.mobility(Library.chinTuck)])
        scheduler.presentedSlot = -1
        overlay.show(slot: .now(session), notes: [], snoozesLeft: 0) { [weak self] _ in
            self?.overlay.close()
            self?.scheduler.dismissed()
        }
    }

    /// The first session of a training day starts with the check-in, then shows the session re-planned from it.
    private func present(_ slot: Slot, activate: Bool) {
        let now = Date()
        guard store.checkIn(for: now) == nil else { return showSession(slot, activate: activate) }
        overlay.showCheckIn(day: Store.dayKey(now), existing: nil, recent: store.checkIns, activate: activate) { [weak self] checkIn in
            guard let self else { return }
            store.saveCheckIn(checkIn)
            let tailored = store.slots(for: now).first { $0.index == slot.index } ?? slot
            showSession(tailored)
        }
    }

    private func showSession(_ slot: Slot, activate: Bool = true) {
        let now = Date()
        overlay.show(slot: slot, notes: store.plan(for: now).notes, snoozesLeft: scheduler.snoozesLeft(slot), activate: activate) { [weak self] outcome in
            guard let self else { return }
            if slot.index >= 0 { Notifier.shared.clear(slot.index, day: Store.dayKey(now)) }
            switch outcome {
            case .done(let feedback, let weights, let added):
                store.log(.done, slot: slot, on: Date(), feedback: feedback, usedWeights: weights, extraItems: added)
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

    /// Closing the dashboard (red button, ⌘W) must leave the menu bar item and scheduler running.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private var dashboard: NSWindow?

    func openDashboard() {
        if let onboarding, onboarding.isOpen { return onboarding.show() }
        showDashboard()
    }

    /// Opens or raises the dashboard. With a `tab`, the window's content is rebuilt so it opens on that tab.
    func showDashboard(tab: DashboardView.Tab? = nil) {
        let isNew = dashboard == nil
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let size = NSSize(width: min(1200, visible.width * 0.92), height: min(860, visible.height * 0.92))
        let w = dashboard ?? NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        if isNew {
            w.title = "Kettlebell Buddy"
            w.isReleasedWhenClosed = false
            w.collectionBehavior = [.fullScreenPrimary]
            w.center()
            dashboard = w
        }
        if isNew || tab != nil {
            w.contentView = NSHostingView(rootView: DashboardView(store: store, scheduler: scheduler, startSlot: startSlot, startWorkout: startWorkout, startCustom: startCustom, updateCheckIn: updateCheckIn, initialTab: tab))
        }
        if w.isMiniaturized { w.deminiaturize(nil) }
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Downloaded copies start at login as a macOS login item (System Settings › General › Login Items).
    /// `make install` uses a LaunchAgent instead, so this steps aside when that's present.
    private func registerLoginItem() {
        let agent = NSHomeDirectory() + "/Library/LaunchAgents/com.petekincaid.kettlebellcoach.plist"
        guard Bundle.main.bundleURL.pathExtension == "app", !FileManager.default.fileExists(atPath: agent),
              SMAppService.mainApp.status == .notRegistered else { return }
        try? SMAppService.mainApp.register()
    }

    private func installMainMenu() {
        let main = NSMenu()

        let appMenu = NSMenu(title: "Kettlebell Buddy")
        appMenu.addItem(menuItem("About Kettlebell Buddy", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), target: NSApp))
        appMenu.addItem(menuItem("Check for Updates…", #selector(checkForUpdates), target: self))
        appMenu.addItem(.separator())
        appMenu.addItem(menuItem("Settings…", #selector(openSettings), key: ",", target: self))
        appMenu.addItem(.separator())
        appMenu.addItem(menuItem("Hide Kettlebell Buddy", #selector(NSApplication.hide(_:)), key: "h", target: NSApp))
        appMenu.addItem(.separator())
        appMenu.addItem(menuItem("Quit Kettlebell Buddy", #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))

        let sessionMenu = NSMenu(title: "Session")
        sessionMenu.addItem(menuItem("Open Dashboard", #selector(openDashboardFromMenu), key: "1", target: self))
        sessionMenu.addItem(menuItem("Start Next Session", #selector(startNextSession), key: "n", target: self))
        sessionMenu.addItem(menuItem("Check In…", #selector(checkInFromMenu), target: self))
        sessionMenu.addItem(menuItem("Import Log…", #selector(importLog), target: self))

        // Nil targets go to whichever window or text field is focused, like any Mac app.
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(menuItem("Undo", Selector(("undo:")), key: "z"))
        let redo = menuItem("Redo", Selector(("redo:")), key: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(menuItem("Cut", #selector(NSText.cut(_:)), key: "x"))
        editMenu.addItem(menuItem("Copy", #selector(NSText.copy(_:)), key: "c"))
        editMenu.addItem(menuItem("Paste", #selector(NSText.paste(_:)), key: "v"))
        editMenu.addItem(menuItem("Select All", #selector(NSText.selectAll(_:)), key: "a"))

        let viewMenu = NSMenu(title: "View")
        let fullScreen = menuItem("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), key: "f")
        fullScreen.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fullScreen)

        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(menuItem("Minimize", #selector(NSWindow.performMiniaturize(_:)), key: "m"))
        windowMenu.addItem(menuItem("Zoom", #selector(NSWindow.performZoom(_:))))
        windowMenu.addItem(menuItem("Close", #selector(NSWindow.performClose(_:)), key: "w"))
        windowMenu.addItem(.separator())
        windowMenu.addItem(menuItem("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)), target: NSApp))

        for submenu in [appMenu, editMenu, viewMenu, sessionMenu, windowMenu] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            main.addItem(item)
        }
        NSApp.mainMenu = main
        NSApp.windowsMenu = windowMenu
    }

    private func menuItem(_ title: String, _ action: Selector, key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = target
        return item
    }

    @objc private func openSettings() { showDashboard(tab: .settings) }
    @objc private func openDashboardFromMenu() { showDashboard() }
    @objc private func startNextSession() { scheduler.startNow() }
    @objc private func checkInFromMenu() { updateCheckIn() }

    /// Merges a log.json from the web app on a phone (or another Mac) into this one.
    @objc private func importLog() {
        let panel = NSOpenPanel()
        panel.title = "Import a Kettlebell Buddy log"
        panel.message = "Pick the log.json you exported from Kettlebell Buddy on your phone. Its sessions, check-ins and progression are merged into this Mac's log."
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let alert = NSAlert()
        do {
            let s = try store.importLog(from: url)
            alert.messageText = "Log merged"
            alert.informativeText = "Added \(s.sessions) session\(s.sessions == 1 ? "" : "s"), \(s.checkIns) check-in\(s.checkIns == 1 ? "" : "s")"
                + (s.workouts > 0 ? " and \(s.workouts) workout\(s.workouts == 1 ? "" : "s")." : ".")
        } catch {
            alert.alertStyle = .warning
            alert.messageText = "That file couldn't be merged"
            alert.informativeText = "It isn't a Kettlebell Buddy log.json, or it's damaged. (\(error.localizedDescription))"
        }
        alert.runModal()
    }

    @MainActor @objc private func checkForUpdates() { Updater.shared.checkNow() }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(startNextSession): return scheduler.nextOpenSlot() != nil && !scheduler.overlayVisible
        case #selector(checkInFromMenu): return !scheduler.overlayVisible
        default: return true
        }
    }

    /// Starts (or redoes) a scheduled session from the dashboard. An open or minimized session is replaced.
    func startSlot(_ slot: Slot) {
        closeOpenOverlay()
        scheduler.start(slot)
    }

    /// Starts a workout on demand, tailored to today's check-in. Logged as an extra session.
    func startWorkout(_ workout: Program.Workout) {
        closeOpenOverlay()
        let now = Date()
        var sessions = [Program.session(for: workout, start: store.startDate, progress: store.progress, date: now)]
        _ = Tailor.apply(&sessions, checkIn: store.checkIn(for: now), history: store.checkIns, yesterday: [], seed: 0)
        scheduler.start(.now(sessions[0], date: now))
    }

    /// Starts a workout you built, tailored to today's check-in. Logged as an extra session.
    func startCustom(_ workout: CustomWorkout) {
        var sessions = [workout.session()]
        guard !sessions[0].items.isEmpty else { return }
        closeOpenOverlay()
        let now = Date()
        _ = Tailor.apply(&sessions, checkIn: store.checkIn(for: now), history: store.checkIns, yesterday: [], seed: 0)
        scheduler.start(.now(sessions[0], date: now))
    }

    private func closeOpenOverlay() {
        guard scheduler.overlayVisible else { return }
        Speech.shared.stop()
        overlay.close()
        scheduler.dismissed()
    }

    func restoreOverlay() {
        overlay.restore()
    }

    /// From the menu: change today's check-in (pain can change during the day). Re-plans the rest of the day.
    func updateCheckIn() {
        closeOpenOverlay()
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
            MenuView(store: delegate.store, scheduler: delegate.scheduler, updateCheckIn: delegate.updateCheckIn, restore: delegate.restoreOverlay, openDashboard: delegate.openDashboard, startWorkout: delegate.startWorkout)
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
        Image(nsImage: KettlebellGlyph.menuBarImage)
        Text(streak > 0 ? "\(streak)" : "")
    }
}
