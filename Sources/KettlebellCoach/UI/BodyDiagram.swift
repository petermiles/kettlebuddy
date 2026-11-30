import SwiftUI

/// Front and back muscle maps. Click a muscle group to cycle its pain: mild → moderate → severe → none.
/// Each level has a colour and a numeral (1, 2, 3) so it never relies on colour alone.
struct BodyDiagram: View {
    @Binding var checkIn: CheckIn
    @State private var hovered: PainArea?

    static let colors: [Color] = [.white.opacity(0.10), .yellow, .orange, .red]
    private static let figureHeight: CGFloat = 470
    private static let frontCanvasHeight: CGFloat = 1955
    private static let backCanvasHeight: CGFloat = 2200
    private static let helperText = Color.white.opacity(0.7)

    private static let frontBadges = badgeCenters(BodyMapData.front, scale: figureHeight / frontCanvasHeight)
    private static let backBadges = badgeCenters(BodyMapData.back, scale: figureHeight / backCanvasHeight)

    private var marked: [PainArea] { PainArea.allCases.filter { checkIn.level($0) > 0 } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 40) {
                figure("Front", BodyMapData.front, canvasHeight: Self.frontCanvasHeight, badges: Self.frontBadges)
                figure("Back", BodyMapData.back, canvasHeight: Self.backCanvasHeight, badges: Self.backBadges)
            }
            // The drawing is mouse-only, so VoiceOver gets one adjustable row per area instead.
            .accessibilityRepresentation {
                VStack {
                    ForEach(PainArea.allCases) { area in
                        Text(area.label)
                            .accessibilityLabel(area.label)
                            .accessibilityValue(CheckIn.levels[checkIn.level(area)])
                            .accessibilityHint("Swipe up or down to change the pain level.")
                            .accessibilityAdjustableAction { direction in
                                switch direction {
                                case .increment: setLevel(area, min(checkIn.level(area) + 1, 3))
                                case .decrement: setLevel(area, max(checkIn.level(area) - 1, 0))
                                @unknown default: break
                                }
                            }
                    }
                }
            }
            // Fixed-size rows so hovering (which changes the text) never moves anything.
            HStack(spacing: 14) {
                ForEach(1..<4) { level in
                    HStack(spacing: 6) {
                        LevelBadge(level: level, size: 20)
                        Text(CheckIn.levels[level])
                    }
                }
            }
            .font(.system(size: 14))
            Text(hovered.map { "\($0.label): \(CheckIn.levels[checkIn.level($0)])" } ?? "Click where it hurts. Click again to make it worse; a 4th click clears it.")
                .font(.system(size: 14))
                .foregroundStyle(hovered == nil ? Self.helperText : .white)
                .lineLimit(1)
                .frame(width: 560, height: 22, alignment: .leading)
            markedRow
        }
    }

    /// Keyboard-friendly list of the areas that hurt; each pill cycles its level like a click on the map.
    /// Always the same height, scrolls sideways when it overflows.
    private var markedRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if marked.isEmpty {
                    Text("Nothing marked: no pain today.")
                        .font(.system(size: 14))
                        .foregroundStyle(Self.helperText)
                } else {
                    ForEach(marked) { area in
                        let level = checkIn.level(area)
                        Button { cycle(area) } label: {
                            HStack(spacing: 6) {
                                LevelBadge(level: level, size: 20)
                                Text("\(area.label) · \(CheckIn.levels[level])")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 4)
                            .background(.white.opacity(0.14), in: Capsule())
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .help("Click to make it worse; after Severe it clears.")
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .frame(width: 560, height: 36, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func setLevel(_ area: PainArea, _ level: Int) {
        checkIn.pain[area.rawValue] = level == 0 ? nil : level
    }

    private func cycle(_ area: PainArea) {
        setLevel(area, (checkIn.level(area) + 1) % 4)
    }

    /// Drawing only; one transparent layer on top takes every click and hover and finds the muscle
    /// under the pointer by its outline, so overlapping layers can't swallow clicks.
    private func figure(_ title: String, _ muscles: [BodyMapData.Muscle], canvasHeight: CGFloat, badges: [PainArea: [CGPoint]]) -> some View {
        let scale = Self.figureHeight / canvasHeight
        let shapes = muscles.map { MuscleShape(polygons: $0.polygons, scale: scale) }
        let bounds = CGRect(x: 0, y: 0, width: 1000 * scale, height: Self.figureHeight)

        func area(at point: CGPoint) -> PainArea? {
            for i in muscles.indices.reversed() where muscles[i].area != nil {
                if shapes[i].path(in: bounds).contains(point) { return muscles[i].area }
            }
            return nil
        }

        return VStack(spacing: 8) {
            Text(title).font(.headline).foregroundStyle(Self.helperText)
            ZStack(alignment: .topLeading) {
                ForEach(muscles.indices, id: \.self) { i in
                    if let a = muscles[i].area {
                        let level = checkIn.level(a)
                        let isHovered = hovered == a
                        shapes[i]
                            .fill(level > 0 ? Self.colors[level] : .white.opacity(isHovered ? 0.4 : 0.22))
                            .overlay { shapes[i].stroke(isHovered ? Color.white : Color.white.opacity(0.35), lineWidth: isHovered ? 1.5 : 0.6) }
                    } else {
                        shapes[i].fill(.white.opacity(0.08))
                    }
                }
                ForEach(PainArea.allCases) { a in
                    let level = checkIn.level(a)
                    if level > 0, let centers = badges[a] {
                        ForEach(centers.indices, id: \.self) { n in
                            LevelBadge(level: level, size: 20)
                                .position(centers[n])
                        }
                    }
                }
                .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point): hovered = area(at: point)
                        case .ended: hovered = nil
                        }
                    }
                    .gesture(SpatialTapGesture().onEnded { tap in
                        guard let a = area(at: tap.location) else { return }
                        cycle(a)
                    })
            }
            .frame(width: bounds.width, height: bounds.height, alignment: .topLeading)
            .accessibilityElement(children: .ignore)
        }
    }

    /// Where to draw each area's level badge: the centroid of each of its larger polygons, scaled to the figure.
    /// Tiny slivers are skipped so an area gets a badge per limb or side, not per fragment.
    private static func badgeCenters(_ muscles: [BodyMapData.Muscle], scale: CGFloat) -> [PainArea: [CGPoint]] {
        var found: [PainArea: [(center: CGPoint, size: Double)]] = [:]
        for muscle in muscles {
            guard let area = muscle.area else { continue }
            for points in muscle.polygons where points.count >= 6 {
                let c = centroid(of: points)
                found[area, default: []].append((CGPoint(x: c.center.x * scale, y: c.center.y * scale), c.size))
            }
        }
        return found.mapValues { (entries: [(center: CGPoint, size: Double)]) -> [CGPoint] in
            let largest = entries.map(\.size).max() ?? 0
            return entries.filter { $0.size >= largest * 0.25 }.map(\.center)
        }
    }

    /// Area-weighted centroid of a flat x, y polygon, plus its area. Falls back to the vertex average for degenerate shapes.
    private static func centroid(of points: [Double]) -> (center: CGPoint, size: Double) {
        let count = points.count / 2
        var twiceArea = 0.0, cx = 0.0, cy = 0.0
        var sumX = 0.0, sumY = 0.0
        for i in 0..<count {
            let j = (i + 1) % count
            let x0 = points[2 * i], y0 = points[2 * i + 1]
            let x1 = points[2 * j], y1 = points[2 * j + 1]
            let cross = x0 * y1 - x1 * y0
            twiceArea += cross
            cx += (x0 + x1) * cross
            cy += (y0 + y1) * cross
            sumX += x0
            sumY += y0
        }
        guard abs(twiceArea) > 1 else {
            return (CGPoint(x: sumX / Double(count), y: sumY / Double(count)), 0)
        }
        return (CGPoint(x: cx / (3 * twiceArea), y: cy / (3 * twiceArea)), abs(twiceArea) / 2)
    }
}

/// A pain level as a coloured disc with its numeral, so the level reads without colour.
private struct LevelBadge: View {
    let level: Int
    let size: CGFloat

    var body: some View {
        Text("\(level)")
            .font(.system(size: size * 0.65, weight: .heavy, design: .rounded))
            .foregroundStyle(.black)
            .frame(width: size, height: size)
            .background(BodyDiagram.colors[min(max(level, 0), 3)], in: Circle())
            .overlay(Circle().stroke(.black.opacity(0.8), lineWidth: 1.5))
    }
}

/// One muscle group: one or more polygons (flat x, y lists) scaled from the 1000-wide source canvas.
private struct MuscleShape: Shape {
    let polygons: [[Double]]
    let scale: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for points in polygons where points.count >= 6 {
            path.move(to: CGPoint(x: points[0] * scale, y: points[1] * scale))
            for i in stride(from: 2, to: points.count - 1, by: 2) {
                path.addLine(to: CGPoint(x: points[i] * scale, y: points[i + 1] * scale))
            }
            path.closeSubpath()
        }
        return path
    }
}
