import SwiftUI

/// Front and back muscle maps. Click a muscle group on the side that hurts to cycle that side's pain:
/// mild → moderate → severe → none. Each level has a colour and a numeral (1, 2, 3) so it never relies on colour alone.
struct BodyDiagram: View {
    @Binding var checkIn: CheckIn
    @State private var hovered: Spot?

    /// One side of one area.
    struct Spot: Hashable {
        let area: PainArea
        let side: Side

        var label: String { area.label(side) }
    }

    /// A muscle group's polygons on one side of the body (both sides and no spot for the head).
    private struct Part {
        let spot: Spot?
        let shape: MuscleShape
    }

    /// Pain fills for none, mild, moderate, severe. Yellow, golden amber and red stay apart from each other and from the
    /// signal orange, and read on the grey ground; the numeral on each badge carries the level too.
    static let colors: [Color] = [
        Theme.ink.opacity(0.07),
        Color(red: 1.0, green: 0.84, blue: 0.2),  // #FFD633
        Color(red: 0.91, green: 0.63, blue: 0.0),  // #E8A100
        Color(red: 0.78, green: 0.09, blue: 0.16),  // #C71729
    ]
    private static let figureHeight: CGFloat = 400
    private static let frontCanvasHeight: CGFloat = 1955
    private static let backCanvasHeight: CGFloat = 2200

    private static let frontParts = parts(BodyMapData.front, canvasHeight: frontCanvasHeight, facingViewer: true)
    private static let backParts = parts(BodyMapData.back, canvasHeight: backCanvasHeight, facingViewer: false)
    private static let frontBadges = badgeCenters(BodyMapData.front, canvasHeight: frontCanvasHeight, facingViewer: true)
    private static let backBadges = badgeCenters(BodyMapData.back, canvasHeight: backCanvasHeight, facingViewer: false)

    private static let spots = PainArea.allCases.flatMap { a in Side.allCases.map { Spot(area: a, side: $0) } }
    private var marked: [Spot] { Self.spots.filter { level($0) > 0 } }

    var body: some View {
        HStack(alignment: .top, spacing: 28) {
            figures
            sideColumn
        }
    }

    private var figures: some View {
        HStack(alignment: .top, spacing: 40) {
            figure("Front", Self.frontParts, canvasHeight: Self.frontCanvasHeight, badges: Self.frontBadges, facingViewer: true)
            figure("Back", Self.backParts, canvasHeight: Self.backCanvasHeight, badges: Self.backBadges, facingViewer: false)
        }
        // The drawing is mouse-only, so VoiceOver gets one adjustable row per area and side instead.
        .accessibilityRepresentation {
            VStack {
                ForEach(Self.spots, id: \.self) { spot in
                    Text(spot.label)
                        .accessibilityLabel(spot.label)
                        .accessibilityValue(CheckIn.levels[level(spot)])
                        .accessibilityHint("Swipe up or down to change the pain level.")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: setLevel(spot, min(level(spot) + 1, 3))
                            case .decrement: setLevel(spot, max(level(spot) - 1, 0))
                            @unknown default: break
                            }
                        }
                }
            }
        }
    }

    /// Beside the figures: the legend, the hover/instruction line, and the marked spots. Fixed size, so hovering
    /// (which changes the text) never moves anything.
    private var sideColumn: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(1..<4) { level in
                    HStack(spacing: 8) {
                        LevelBadge(level: level, size: 20)
                        Text(CheckIn.levels[level])
                    }
                }
            }
            .font(Theme.font(14))
            Text(hovered.map { "\($0.label): \(CheckIn.levels[level($0)])" } ?? "Click where it hurts, on that side. Click again to make it worse; a 4th clears it.")
                .font(Theme.font(14))
                .foregroundStyle(hovered == nil ? Theme.soft : Theme.ink)
                .lineLimit(4)
                .frame(maxWidth: .infinity, minHeight: 76, maxHeight: 76, alignment: .topLeading)
            markedList
        }
        .frame(width: 250, height: Self.figureHeight + 26, alignment: .topLeading)
    }

    /// Keyboard-friendly list of the spots that hurt; each pill cycles its level like a click on the map.
    /// Fills the rest of the side column and scrolls when it overflows.
    private var markedList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 8) {
                if marked.isEmpty {
                    Text("Nothing marked: no pain today.")
                        .font(Theme.font(14))
                        .foregroundStyle(Theme.soft)
                } else {
                    ForEach(marked, id: \.self) { spot in
                        let level = level(spot)
                        Button { cycle(spot) } label: {
                            HStack(spacing: 6) {
                                LevelBadge(level: level, size: 20)
                                Text("\(spot.label) · \(CheckIn.levels[level])")
                                    .font(Theme.font(14, .medium))
                            }
                        }
                        .buttonStyle(PillKeyStyle())
                        .help("Click to make it worse; after Severe it clears.")
                    }
                }
            }
            .padding(.vertical, 2).padding(.horizontal, 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    private func level(_ spot: Spot) -> Int { checkIn.level(spot.area, spot.side) }

    private func setLevel(_ spot: Spot, _ level: Int) {
        checkIn.setLevel(spot.area, spot.side, level)
    }

    private func cycle(_ spot: Spot) {
        setLevel(spot, (level(spot) + 1) % 4)
    }

    /// Drawing only; one transparent layer on top takes every click and hover and finds the muscle
    /// under the pointer by its outline, so overlapping layers can't swallow clicks.
    private func figure(_ title: String, _ parts: [Part], canvasHeight: CGFloat, badges: [Spot: [CGPoint]], facingViewer: Bool) -> some View {
        let bounds = CGRect(x: 0, y: 0, width: 1000 * Self.figureHeight / canvasHeight, height: Self.figureHeight)

        func spot(at point: CGPoint) -> Spot? {
            parts.reversed().first { $0.spot != nil && $0.shape.path(in: bounds).contains(point) }?.spot
        }

        return VStack(spacing: 8) {
            // The front figure faces you, so its right side is on your left.
            HStack {
                Caps(facingViewer ? "R" : "L", size: 13)
                Spacer()
                Caps(title, size: 13, color: Theme.ink)
                Spacer()
                Caps(facingViewer ? "L" : "R", size: 13)
            }
            .frame(width: bounds.width)
            ZStack(alignment: .topLeading) {
                ForEach(parts.indices, id: \.self) { i in
                    if let s = parts[i].spot {
                        let level = level(s)
                        let isHovered = hovered == s
                        parts[i].shape
                            .fill(level > 0 ? Self.colors[level] : Theme.key)
                            .overlay {
                                parts[i].shape.stroke(
                                    isHovered ? Theme.ink : (level > 0 ? Theme.ink.opacity(0.55) : Theme.hair),
                                    lineWidth: isHovered ? 1.5 : 0.8)
                            }
                    } else {
                        parts[i].shape.fill(Theme.hair.opacity(0.55))
                    }
                }
                ForEach(marked, id: \.self) { s in
                    if let centers = badges[s] {
                        ForEach(centers.indices, id: \.self) { n in
                            LevelBadge(level: level(s), size: 20)
                                .position(centers[n])
                        }
                    }
                }
                .allowsHitTesting(false)
                Color.clear
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let point): hovered = spot(at: point)
                        case .ended: hovered = nil
                        }
                    }
                    .gesture(SpatialTapGesture().onEnded { tap in
                        guard let s = spot(at: tap.location) else { return }
                        cycle(s)
                    })
            }
            .frame(width: bounds.width, height: bounds.height, alignment: .topLeading)
            .accessibilityElement(children: .ignore)
        }
    }

    /// The body side a polygon is on, from its centroid: left of the midline is the body's right when it faces you.
    private static func side(ofCenterX x: Double, facingViewer: Bool) -> Side {
        (x < 500) == facingViewer ? .right : .left
    }

    /// Splits each muscle group into a part per body side, in drawing order.
    private static func parts(_ muscles: [BodyMapData.Muscle], canvasHeight: CGFloat, facingViewer: Bool) -> [Part] {
        let scale = figureHeight / canvasHeight
        return muscles.flatMap { muscle -> [Part] in
            guard let area = muscle.area else { return [Part(spot: nil, shape: MuscleShape(polygons: muscle.polygons, scale: scale))] }
            let bySide = Dictionary(grouping: muscle.polygons.filter { $0.count >= 6 }) {
                side(ofCenterX: centroid(of: $0).center.x, facingViewer: facingViewer)
            }
            return Side.allCases.compactMap { s in
                bySide[s].map { Part(spot: Spot(area: area, side: s), shape: MuscleShape(polygons: $0, scale: scale)) }
            }
        }
    }

    /// Where to draw each spot's level badge: the centroid of each of its larger polygons, scaled to the figure.
    /// Tiny slivers are skipped so an area gets a badge per limb or side, not per fragment.
    private static func badgeCenters(_ muscles: [BodyMapData.Muscle], canvasHeight: CGFloat, facingViewer: Bool) -> [Spot: [CGPoint]] {
        let scale = figureHeight / canvasHeight
        var found: [PainArea: [(center: CGPoint, size: Double)]] = [:]
        for muscle in muscles {
            guard let area = muscle.area else { continue }
            for points in muscle.polygons where points.count >= 6 {
                found[area, default: []].append(centroid(of: points))
            }
        }
        var badges: [Spot: [CGPoint]] = [:]
        for (area, entries) in found {
            let largest = entries.map(\.size).max() ?? 0
            for e in entries where e.size >= largest * 0.25 {
                let spot = Spot(area: area, side: side(ofCenterX: e.center.x, facingViewer: facingViewer))
                badges[spot, default: []].append(CGPoint(x: e.center.x * scale, y: e.center.y * scale))
            }
        }
        return badges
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
            .font(Theme.font(size * 0.65, .bold))
            .foregroundStyle(level >= 3 ? Color.white : Theme.ink)
            .frame(width: size, height: size)
            .background(BodyDiagram.colors[min(max(level, 0), 3)], in: Circle())
            .overlay(Circle().stroke(Theme.ink, lineWidth: 1.5))
    }
}

/// A small plain key for a marked spot: key-white cap, darker lower edge, sinks when pressed.
private struct PillKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return configuration.label
            .foregroundStyle(Theme.ink)
            .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 4)
            .frame(minHeight: 30)
            .background(
                ZStack(alignment: .top) {
                    shape.fill(Color.black.opacity(0.16))
                    shape.fill(Theme.key).padding(.bottom, pressed ? 1 : 2)
                }
            )
            .shadow(color: .black.opacity(pressed ? 0.1 : 0.2), radius: pressed ? 1 : 3, y: pressed ? 1 : 2)
            .offset(y: pressed ? 1 : 0)
            .contentShape(shape)
            .animation(.easeOut(duration: 0.09), value: pressed)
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
