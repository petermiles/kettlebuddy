import AppKit
import SwiftUI

private final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Covers every display, above full-screen apps and on every Space, until the snack is resolved.
final class OverlayController {
    private var windows: [NSWindow] = []

    /// Debug: show the snack in one ordinary window instead of taking over every display.
    var windowed = false

    func show(slot: Slot, notes: [String], snoozesLeft: Int, finish: @escaping (SnackOutcome) -> Void) {
        present(AnyView(SnackFlowView(slot: slot, notes: notes, snoozesLeft: snoozesLeft) { [weak self] outcome in
            Speech.shared.stop()
            self?.close()
            finish(outcome)
        }))
    }

    func showCheckIn(day: String, existing: CheckIn?, recent: [CheckIn], finish: @escaping (CheckIn) -> Void) {
        present(AnyView(CheckInView(day: day, existing: existing, recent: recent) { [weak self] checkIn in
            self?.close()
            finish(checkIn)
        }))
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
            let host = NSHostingView(rootView: screen == main ? content : AnyView(BlockerView()))
            host.sizingOptions = [] // keep the window exactly the screen's size, whatever the content wants
            window.contentView = host
            windows.append(window)
            window.orderFrontRegardless()
            if screen == main { window.makeKey() }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func close() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }
}
