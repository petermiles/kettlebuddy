import SwiftUI

/// Front and back body outlines. Click a region to cycle its pain: mild → moderate → severe → none.
struct BodyDiagram: View {
    @Binding var checkIn: CheckIn
    @State private var hovered: PainArea?

    static let colors: [Color] = [.white.opacity(0.10), .yellow, .orange, .red]

    private enum Shape { case ellipse, capsule, rounded }

    private struct Region {
        let area: PainArea?
        let rect: CGRect
        let shape: Shape
    }

    /// Shared silhouette pieces (not clickable), in a 200×470 canvas.
    private static let base: [Region] = [
        Region(area: nil, rect: CGRect(x: 74, y: 8, width: 52, height: 62), shape: .ellipse),      // head
        Region(area: nil, rect: CGRect(x: 60, y: 88, width: 80, height: 130), shape: .rounded),    // torso
        Region(area: nil, rect: CGRect(x: 30, y: 98, width: 24, height: 92), shape: .capsule),     // upper arm R
        Region(area: nil, rect: CGRect(x: 146, y: 98, width: 24, height: 92), shape: .capsule),    // upper arm L
        Region(area: nil, rect: CGRect(x: 24, y: 186, width: 22, height: 82), shape: .capsule),    // forearm R
        Region(area: nil, rect: CGRect(x: 154, y: 186, width: 22, height: 82), shape: .capsule),   // forearm L
        Region(area: nil, rect: CGRect(x: 64, y: 372, width: 30, height: 70), shape: .capsule),    // shin R
        Region(area: nil, rect: CGRect(x: 106, y: 372, width: 30, height: 70), shape: .capsule),   // shin L
    ]

    private static let front: [Region] = [
        Region(area: .neck, rect: CGRect(x: 86, y: 66, width: 28, height: 24), shape: .rounded),
        Region(area: .shoulders, rect: CGRect(x: 32, y: 84, width: 40, height: 34), shape: .ellipse),
        Region(area: .shoulders, rect: CGRect(x: 128, y: 84, width: 40, height: 34), shape: .ellipse),
        Region(area: .wrists, rect: CGRect(x: 20, y: 262, width: 30, height: 34), shape: .ellipse),
        Region(area: .wrists, rect: CGRect(x: 150, y: 262, width: 30, height: 34), shape: .ellipse),
        Region(area: .hips, rect: CGRect(x: 58, y: 212, width: 84, height: 46), shape: .rounded),
        Region(area: .thighs, rect: CGRect(x: 60, y: 256, width: 38, height: 96), shape: .capsule),
        Region(area: .thighs, rect: CGRect(x: 102, y: 256, width: 38, height: 96), shape: .capsule),
        Region(area: .knees, rect: CGRect(x: 62, y: 344, width: 34, height: 34), shape: .ellipse),
        Region(area: .knees, rect: CGRect(x: 104, y: 344, width: 34, height: 34), shape: .ellipse),
        Region(area: .calvesAnkles, rect: CGRect(x: 62, y: 432, width: 34, height: 28), shape: .ellipse),
        Region(area: .calvesAnkles, rect: CGRect(x: 104, y: 432, width: 34, height: 28), shape: .ellipse),
    ]

    private static let back: [Region] = [
        Region(area: .neck, rect: CGRect(x: 86, y: 66, width: 28, height: 24), shape: .rounded),
        Region(area: .shoulders, rect: CGRect(x: 32, y: 84, width: 40, height: 34), shape: .ellipse),
        Region(area: .shoulders, rect: CGRect(x: 128, y: 84, width: 40, height: 34), shape: .ellipse),
        Region(area: .upperBack, rect: CGRect(x: 66, y: 92, width: 68, height: 72), shape: .rounded),
        Region(area: .lowerBack, rect: CGRect(x: 68, y: 166, width: 64, height: 46), shape: .rounded),
        Region(area: .wrists, rect: CGRect(x: 20, y: 262, width: 30, height: 34), shape: .ellipse),
        Region(area: .wrists, rect: CGRect(x: 150, y: 262, width: 30, height: 34), shape: .ellipse),
        Region(area: .hips, rect: CGRect(x: 58, y: 212, width: 84, height: 46), shape: .rounded),
        Region(area: .hamstrings, rect: CGRect(x: 60, y: 256, width: 38, height: 104), shape: .capsule),
        Region(area: .hamstrings, rect: CGRect(x: 102, y: 256, width: 38, height: 104), shape: .capsule),
        Region(area: .calvesAnkles, rect: CGRect(x: 62, y: 364, width: 34, height: 96), shape: .capsule),
        Region(area: .calvesAnkles, rect: CGRect(x: 104, y: 364, width: 34, height: 96), shape: .capsule),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 40) {
                figure("Front", Self.front)
                figure("Back", Self.back)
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
            .frame(width: 520)
        }
    }

    private func figure(_ title: String, _ regions: [Region]) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.headline).foregroundStyle(.secondary)
            ZStack {
                ForEach(Self.base.indices, id: \.self) { i in
                    shape(Self.base[i], fill: .white.opacity(0.10), stroke: .clear, width: 0)
                }
                ForEach(regions.indices, id: \.self) { i in
                    let r = regions[i]
                    let area = r.area!
                    let level = checkIn.level(area)
                    shape(r,
                          fill: level == 0 ? (hovered == area ? .white.opacity(0.35) : .white.opacity(0.18)) : Self.colors[level],
                          stroke: hovered == area ? .white : .white.opacity(0.25),
                          width: hovered == area ? 2 : 1)
                        .onHover { inside in hovered = inside ? area : (hovered == area ? nil : hovered) }
                        .onTapGesture {
                            let next = (level + 1) % 4
                            checkIn.pain[area.rawValue] = next == 0 ? nil : next
                        }
                        .help(area.label)
                }
            }
            .frame(width: 200, height: 470)
        }
    }

    private func outline(_ r: Region) -> AnyShape {
        switch r.shape {
        case .ellipse: AnyShape(Ellipse())
        case .capsule: AnyShape(Capsule())
        case .rounded: AnyShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    /// A region drawn and hit-tested at its own spot in the 200×470 canvas.
    private func shape(_ r: Region, fill: Color, stroke: Color, width: CGFloat) -> some View {
        outline(r)
            .fill(fill)
            .overlay { outline(r).stroke(stroke, lineWidth: width) }
            .contentShape(outline(r))
            .frame(width: r.rect.width, height: r.rect.height)
            .position(x: r.rect.midX, y: r.rect.midY)
    }
}
