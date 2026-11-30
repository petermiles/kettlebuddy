import AppKit
import SwiftUI

/// The snack and check-in window: an ordinary titled window (move, resize, full screen, ⌘M, ⌘W, ⌘Q all work)
/// that floats above other apps' windows until the snack is resolved. Minimizing or closing it is a short
/// "give me a moment": the snack keeps its place and comes back after `returnAfter` (or from the menu bar).
/// Pushing a snack later is Snooze's job, which is limited.
final class OverlayController: NSObject, NSWindowDelegate {
    static let returnAfter: TimeInterval = 2 * 60

    private var window: NSWindow?
    private var returnTimer: Timer?
    private(set) var minimized = false
    /// Called when the window is minimized (true) or brought back (false).
    var onMinimizedChange: ((Bool) -> Void)?

    func show(slot: Slot, notes: [String], snoozesLeft: Int, finish: @escaping (SnackOutcome) -> Void) {
        present(AnyView(SnackFlowView(slot: slot, notes: notes, snoozesLeft: snoozesLeft, minimize: { [weak self] in self?.minimize() }) { [weak self] outcome in
            Speech.shared.stop()
            self?.close()
            finish(outcome)
        }))
    }

    func showCheckIn(day: String, existing: CheckIn?, recent: [CheckIn], finish: @escaping (CheckIn) -> Void) {
        present(AnyView(CheckInView(day: day, existing: existing, recent: recent, minimize: { [weak self] in self?.minimize() }) { [weak self] checkIn in
            self?.close()
            finish(checkIn)
        }))
    }

    func minimize() {
        guard let window, !minimized else { return }
        window.miniaturize(nil)
    }

    func restore() {
        returnTimer?.invalidate()
        guard let window else { return }
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func present(_ content: AnyView) {
        close()
        let screen = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let size = Self.debugSize ?? NSSize(width: max(960, screen.width * 0.86), height: max(660, screen.height * 0.88))
        let frame = NSRect(x: screen.midX - min(size.width, screen.width) / 2, y: screen.midY - min(size.height, screen.height) / 2,
                           width: min(size.width, screen.width), height: min(size.height, screen.height))
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Kettlebell snack"
        window.minSize = NSSize(width: 760, height: 520)
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenPrimary]
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(white: 0.08, alpha: 1)
        window.delegate = self
        window.contentView = NSHostingView(rootView: FitToWindow { content })
        window.setFrame(frame, display: true)
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        returnTimer?.invalidate()
        if minimized { minimized = false; onMinimizedChange?(false) }
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
    }

    // Closing (⌘W, the red button) minimizes instead: the snack isn't resolved until you finish, snooze or skip it.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        minimize()
        return false
    }

    func windowDidMiniaturize(_ notification: Notification) {
        Speech.shared.stop()
        minimized = true
        onMinimizedChange?(true)
        returnTimer?.invalidate()
        returnTimer = Timer.scheduledTimer(withTimeInterval: Self.returnAfter, repeats: false) { [weak self] _ in self?.restore() }
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        returnTimer?.invalidate()
        minimized = false
        onMinimizedChange?(false)
    }

    /// Debug: `--window-size 1280x800` opens windows at that size, to check layouts for other screens.
    static var debugSize: NSSize? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--window-size"), i + 1 < args.count else { return nil }
        let wh = args[i + 1].split(separator: "x").compactMap { Double($0) }
        return wh.count == 2 ? NSSize(width: wh[0], height: wh[1]) : nil
    }
}

/// Lays the content out for a reference screen and scales it to the window, so the same screens read well
/// from a small laptop window up to a full-screen ultrawide. The content gets the window's aspect ratio.
struct FitToWindow<Content: View>: View {
    static var reference: CGSize { CGSize(width: 1440, height: 900) }
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { geo in
            let s = min(max(min(geo.size.width / Self.reference.width, geo.size.height / Self.reference.height), 0.5), 1.6)
            content
                .frame(width: geo.size.width / s, height: geo.size.height / s)
                .scaleEffect(s, anchor: .topLeading)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }
}

/// Top-right button on every snack screen. ⌘M (Window › Minimize) does the same.
struct MinimizeButton: View {
    let minimize: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            MuteButton()
            Button(action: minimize) {
                Label("Minimize", systemImage: "arrow.down.right.and.arrow.up.left")
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.white.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Hide this for \(Int(OverlayController.returnAfter / 60)) minutes. Bring it back any time from the menu bar.")
        }
        .foregroundStyle(.white)
        .padding(20)
    }
}

/// Turns spoken cues on or off (the same setting as Plan & settings › Voice). ⌘⇧M.
struct MuteButton: View {
    var body: some View {
        let on = Store.current?.settings.voiceEnabled ?? true
        Button {
            Store.current?.updateSettings { $0.voiceEnabled.toggle() }
            if on { Speech.shared.stop() }
        } label: {
            Label(on ? "Voice on" : "Muted", systemImage: on ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(.white.opacity(on ? 0.12 : 0.25), in: Capsule())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("m", modifiers: [.command, .shift])
        .help(on ? "Mute spoken cues" : "Turn spoken cues back on")
        .accessibilityLabel(on ? "Mute voice" : "Unmute voice")
    }
}
