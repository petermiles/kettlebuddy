import SwiftUI

/// Front and back muscle maps for one exercise: primary muscles in strong orange, helpers in light orange.
struct MuscleMapView: View {
    let primary: [Muscle]
    let secondary: [Muscle]
    var height: CGFloat = 220
    var showLegend = true

    /// Which BodyMapData regions draw each muscle.
    static let regions: [Muscle: Set<String>] = [
        .neck: ["neck"], .traps: ["trapezius", "neck"], .frontDelts: ["front_deltoids"], .rearDelts: ["back_deltoids"],
        .chest: ["chest"], .biceps: ["biceps"], .triceps: ["triceps"], .forearms: ["forearm"],
        .upperBack: ["upper_back"], .lowerBack: ["lower_back"], .abs: ["abs"], .obliques: ["obliques"],
        .glutes: ["gluteal"], .hipAbductors: ["abductors"], .adductors: ["adductor"], .quads: ["quadriceps"],
        .hamstrings: ["hamstring"], .calves: ["calves", "left_soleus", "right_soleus"],
    ]

    static let primaryColor = Color(red: 1, green: 0.42, blue: 0.08)
    static let secondaryColor = Color(red: 1, green: 0.72, blue: 0.42)

    var body: some View {
        let strong = Set(primary.flatMap { Self.regions[$0] ?? [] })
        let light = Set(secondary.flatMap { Self.regions[$0] ?? [] }).subtracting(strong)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: height * 0.12) {
                figure(BodyMapData.front, canvasHeight: 1955, strong: strong, light: light, title: "Front")
                figure(BodyMapData.back, canvasHeight: 2200, strong: strong, light: light, title: "Back")
            }
            if showLegend {
                VStack(alignment: .leading, spacing: 4) {
                    legendRow(Self.primaryColor, "Main", primary)
                    if !secondary.isEmpty { legendRow(Self.secondaryColor, "Helping", secondary) }
                }
                .font(.callout)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Muscles worked: \(primary.map(\.label).joined(separator: ", "))"
            + (secondary.isEmpty ? "" : ". Helping: \(secondary.map(\.label).joined(separator: ", "))"))
    }

    private func figure(_ muscles: [BodyMapData.Muscle], canvasHeight: CGFloat, strong: Set<String>, light: Set<String>, title: String) -> some View {
        let scale = height / canvasHeight
        return VStack(spacing: 4) {
            Text(title).font(.caption).foregroundStyle(Color.primary.opacity(0.7))
            ZStack(alignment: .topLeading) {
                ForEach(muscles.indices, id: \.self) { i in
                    let m = muscles[i]
                    let fill: Color = strong.contains(m.name) ? Self.primaryColor
                        : light.contains(m.name) ? Self.secondaryColor
                        : Color.primary.opacity(m.name == "head" ? 0.12 : 0.18)
                    MapShape(polygons: m.polygons, scale: scale).fill(fill)
                }
            }
            .frame(width: 1000 * scale, height: height, alignment: .topLeading)
        }
    }

    private func legendRow(_ color: Color, _ title: String, _ muscles: [Muscle]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(title).bold()
            Text(muscles.map(\.label).joined(separator: ", ")).foregroundStyle(Color.primary.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Polygons from BodyMapData scaled into the figure.
private struct MapShape: Shape {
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
