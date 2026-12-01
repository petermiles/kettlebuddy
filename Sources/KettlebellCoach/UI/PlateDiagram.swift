import SwiftUI

/// Which plates the bell should carry for a dial setting (plates count down from the handle), or, with
/// separate kettlebells, which of your bells to pick up.
struct PlateDiagram: View {
    let weightIndex: Int
    var compact = false

    /// Readable on both the dark overlay and the menu's system appearance.
    private static let mutedText = Color.primary.opacity(0.7)

    var body: some View {
        if Kettlebell.isAdjustable {
            VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                Text("Set the dial to \(Kettlebell.label(weightIndex))")
                    .font(compact ? .headline : .title3.bold())
                HStack(alignment: .top, spacing: 18) {
                    bell
                    if !compact { legend }
                }
            }
        } else {
            separateBells
        }
    }

    /// Your bells side by side, sized by weight, with the one to use in orange.
    private var separateBells: some View {
        let weights = Kettlebell.settings
        let heaviest = weights.last ?? 1
        let pick = min(max(weightIndex, 0), weights.count - 1)
        let shown = compact ? [pick] : Array(weights.indices)
        return VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            if !compact {
                Text("Use your \(Kettlebell.label(pick)) bell").font(.title3.bold())
            }
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(shown, id: \.self) { i in
                    let color = i == pick ? Color.orange : Self.mutedText.opacity(0.45)
                    VStack(spacing: 4) {
                        BellIcon(size: 22 + 34 * weights[i] / heaviest).foregroundStyle(color)
                        Text(Kettlebell.label(i))
                            .font(.system(size: 12, weight: i == pick ? .bold : .regular))
                            .foregroundStyle(i == pick ? Color.orange : Self.mutedText)
                    }
                }
            }
        }
    }

    private var bell: some View {
        VStack(spacing: 3) {
            // Handle and frame top.
            RoundedRectangle(cornerRadius: 22)
                .stroke(Color.primary, lineWidth: 9)
                .frame(width: 92, height: 58)
                .mask(Rectangle().frame(height: 58).offset(y: -6))
            Capsule().fill(Color.red).frame(width: 120, height: 12)
            ForEach(Kettlebell.platesLb.indices, id: \.self) { i in
                let on = i < weightIndex
                ZStack {
                    Capsule()
                        .fill(on ? Color.orange : Color.clear)
                        .overlay(Capsule().stroke(on ? Color.orange : Self.mutedText, style: StrokeStyle(lineWidth: 1.5, dash: on ? [] : [4, 3])))
                    Text(String(format: "%g lb", Kettlebell.platesLb[i]))
                        .font(.caption.monospacedDigit().bold())
                        .foregroundStyle(on ? Color.black : Self.mutedText)
                }
                .frame(width: 140 - CGFloat(abs(i - 2) * 6), height: compact ? 15 : 19)
            }
            Capsule().fill(Color.primary.opacity(0.5)).frame(width: 110, height: 8)
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Orange plates lift with the bell", systemImage: "circle.fill").foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
            Label("Dashed plates stay in the base", systemImage: "circle.dashed").foregroundStyle(Self.mutedText)
                .fixedSize(horizontal: false, vertical: true)
            Text("Frame alone is \(Kettlebell.label(0)). Check the dial clicks fully into place before you lift.")
                .font(.system(size: 14))
                .foregroundStyle(Self.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 240, alignment: .leading)
    }
}

/// A plain kettlebell silhouette: a ball under a handle.
struct BellIcon: View {
    let size: CGFloat

    var body: some View {
        VStack(spacing: -size * 0.08) {
            RoundedRectangle(cornerRadius: size * 0.2)
                .stroke(lineWidth: size * 0.11)
                .frame(width: size * 0.56, height: size * 0.42)
            Circle().frame(width: size, height: size)
        }
    }
}
