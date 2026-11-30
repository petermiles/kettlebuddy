import AppKit

/// A kettlebell drawn in code (SF Symbols has no kettlebell): round body, flat base, thick handle.
/// Used for the menu bar icon (template image); support/AppIcon.icns is rendered from the same shape.
enum KettlebellGlyph {
    /// Adds the kettlebell outline to `path`, fitted into `rect` (y up).
    static func addShape(to path: NSBezierPath, in rect: NSRect) {
        let w = rect.width, h = rect.height
        let cx = rect.midX
        // Body: a circle in the lower ~70%, with its bottom flattened into a base.
        let r = w * 0.40
        let bodyCenter = NSPoint(x: cx, y: rect.minY + h * 0.36)
        let body = NSBezierPath(ovalIn: NSRect(x: cx - r, y: bodyCenter.y - r, width: 2 * r, height: 2 * r))
        path.append(body)
        // Handle: a thick rounded arch on top of the body.
        let handleOuter = NSRect(x: cx - w * 0.30, y: rect.minY + h * 0.52, width: w * 0.60, height: h * 0.46)
        let handle = NSBezierPath(roundedRect: handleOuter, xRadius: w * 0.24, yRadius: w * 0.24)
        let hole = NSBezierPath(roundedRect: handleOuter.insetBy(dx: w * 0.10, dy: h * 0.09).offsetBy(dx: 0, dy: h * 0.02),
                                xRadius: w * 0.15, yRadius: w * 0.15)
        handle.append(hole.reversed)
        path.append(handle)
    }

    /// Black-on-clear template image for the menu bar (macOS tints it).
    static let menuBarImage: NSImage = {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            let path = NSBezierPath()
            addShape(to: path, in: rect.insetBy(dx: 1.5, dy: 0.5))
            // Base cut: flatten the bottom of the ball.
            NSGraphicsContext.current?.saveGraphicsState()
            NSBezierPath(rect: NSRect(x: 0, y: 1.5, width: rect.width, height: rect.height)).addClip()
            NSColor.black.setFill()
            path.fill()
            NSGraphicsContext.current?.restoreGraphicsState()
            return true
        }
        img.isTemplate = true
        return img
    }()
}
