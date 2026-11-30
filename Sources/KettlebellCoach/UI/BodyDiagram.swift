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
            HStack(spacing: 14) {
                ForEach(1..<4) { level in
                    HStack(spacing: 6) {
                        Circle().fill(Self.colors[level]).frame(width: 12, height: 12)
                        Text(CheckIn.levels[level])
                    }
                }
                Spacer()
                Text(hovered.map { "\($0.label): \(CheckIn.levels[checkIn.level($0)])" } ?? "Click where it hurts. Click again to make it worse; a 4th click clears it.")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
            .frame(width: 560)
        }
    }

    private func figure(_ title: String, _ muscles: [BodyMapData.Muscle], canvasHeight: CGFloat) -> some View {
        let scale = Self.figureHeight / canvasHeight
        return VStack(spacing: 8) {
            Text(title).font(.headline).foregroundStyle(.secondary)
            ZStack(alignment: .topLeading) {
                ForEach(muscles.indices, id: \.self) { i in
                    let muscle = muscles[i]
                    let shape = MuscleShape(polygons: muscle.polygons, scale: scale)
                    if let area = muscle.area {
                        let level = checkIn.level(area)
                        let isHovered = hovered == area
                        shape
                            .fill(level > 0 ? Self.colors[level] : .white.opacity(isHovered ? 0.4 : 0.22))
                            .overlay { shape.stroke(isHovered ? Color.white : Color.white.opacity(0.35), lineWidth: isHovered ? 1.5 : 0.6) }
                            .contentShape(shape)
                            .onHover { inside in hovered = inside ? area : (hovered == area ? nil : hovered) }
                            .onTapGesture {
                                let next = (level + 1) % 4
                                checkIn.pain[area.rawValue] = next == 0 ? nil : next
                            }
                            .help(area.label)
                    } else {
                        shape.fill(.white.opacity(0.08))
                            .allowsHitTesting(false)
                    }
                }
            }
            .frame(width: 1000 * scale, height: Self.figureHeight, alignment: .topLeading)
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
