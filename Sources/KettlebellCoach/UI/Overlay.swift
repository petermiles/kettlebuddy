import AppKit
import SwiftUI

private final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Covers every display, above full-screen apps and on every Space, until the snack is resolved.
/// It can always be minimized: a short "give me a moment" that keeps the snack's place and comes back after
/// `returnAfter` (or from the menu bar). Pushing a snack later is Snooze's job, which is limited.
final class OverlayController {
    static let returnAfter: TimeInterval = 2 * 60

    private var windows: [NSWindow] = []
    private var returnTimer: Timer?
    private(set) var minimized = false
    /// Called when the overlay is minimized (true) or brought back (false).
    var onMinimizedChange: ((Bool) -> Void)?

    /// Debug: show the snack in one ordinary window instead of taking over every display.
    var windowed = false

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
        guard !windows.isEmpty, !minimized else { return }
        Speech.shared.stop()
        windows.forEach { $0.orderOut(nil) }
        minimized = true
        onMinimizedChange?(true)
        returnTimer = Timer.scheduledTimer(withTimeInterval: Self.returnAfter, repeats: false) { [weak self] _ in self?.restore() }
    }

    func restore() {
        returnTimer?.invalidate()
        guard minimized else { return }
        minimized = false
        onMinimizedChange?(false)
        windows.forEach { $0.orderFrontRegardless() }
        windows.first?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func present(_ content: AnyView) {
        close()
        let main = NSScreen.main ?? NSScreen.screens[0]
        for screen in windowed ? [main] : NSScreen.screens {
            let frame = windowed ? NSRect(x: 80, y: 80, width: 1500, height: 1150) : screen.frame
            let window = OverlayWindow(contentRect: frame, styleMask: windowed ? [.titled, .closable] : [.borderless], backing: .buffered, defer: false)
            window.setFrame(frame, display: true)
            window.title = "Kettlebell snack"
            if !windowed {
                window.level = .screenSaver
                window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            }
            window.isReleasedWhenClosed = false
            window.backgroundColor = .black
            let host = NSHostingView(rootView: screen == main ? content : AnyView(BlockerView(minimize: { [weak self] in self?.minimize() })))
            host.sizingOptions = [] // keep the window exactly the screen's size, whatever the content wants
            window.contentView = host
            // Main display's window first, so restore() makes it key.
            if screen == main { windows.insert(window, at: 0) } else { windows.append(window) }
            window.orderFrontRegardless()
            if screen == main { window.makeKey() }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        returnTimer?.invalidate()
        if minimized { minimized = false; onMinimizedChange?(false) }
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }
}

/// Top-right button on every overlay screen. ⌘M works too.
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
            .keyboardShortcut("m", modifiers: .command)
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
