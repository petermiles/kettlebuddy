import SwiftUI

/// Front and back muscle maps. Click a muscle group to cycle its pain: mild → moderate → severe → none.
struct BodyDiagram: View {
    @Binding var checkIn: CheckIn
    @State private var hovered: PainArea?

    static let colors: [Color] = [.white.opacity(0.10), .yellow, .orange, .red]
    private static let figureHeight: CGFloat = 470

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 40) {
                figure("Front", BodyMapData.front, canvasHeight: 1955)
                figure("Back", BodyMapData.back, canvasHeight: 2200)
            }
            // Fixed-size rows so hovering (which changes the text) never moves anything.
            HStack(spacing: 14) {
                ForEach(1..<4) { level in
                    HStack(spacing: 6) {
                        Circle().fill(Self.colors[level]).frame(width: 12, height: 12)
                        Text(CheckIn.levels[level])
                    }
                }
            }
            .font(.callout)
            Text(hovered.map { "\($0.label): \(CheckIn.levels[checkIn.level($0)])" } ?? "Click where it hurts. Click again to make it worse; a 4th click clears it.")
                .font(.callout)
                .foregroundStyle(hovered == nil ? .secondary : .primary)
                .lineLimit(1)
                .frame(width: 560, height: 20, alignment: .leading)
        }
    }

    /// Drawing only; one transparent layer on top takes every click and hover and finds the muscle
    /// under the pointer by its outline, so overlapping layers can't swallow clicks.
    private func figure(_ title: String, _ muscles: [BodyMapData.Muscle], canvasHeight: CGFloat) -> some View {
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
            Text(title).font(.headline).foregroundStyle(.secondary)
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
                        let next = (checkIn.level(a) + 1) % 4
                        checkIn.pain[a.rawValue] = next == 0 ? nil : next
                    })
            }
            .frame(width: bounds.width, height: bounds.height, alignment: .topLeading)
        }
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
