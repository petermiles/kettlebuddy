import SwiftUI

/// Which plates the bell should carry for a dial setting (plates count down from the handle), or, with
/// separate kettlebells, which of your bells to pick up. Drawn for a light ground: lit plates are signal
/// orange with ink numbers, the plates that stay in the base are dashed outlines.
struct PlateDiagram: View {
    let weightIndex: Int
    var compact = false

    var body: some View {
        if Kettlebell.isAdjustable {
            VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                Text("set the dial to \(Kettlebell.label(weightIndex))")
                    .font(compact ? Theme.font(17, .medium) : Theme.font(22, .light))
                HStack(alignment: .top, spacing: 18) {
                    bell
                    if !compact { legend }
                }
            }
        } else {
            separateBells
        }
    }

    /// Your bells side by side, sized by weight, with the one to use lit.
    private var separateBells: some View {
        let weights = Kettlebell.settings
        let heaviest = weights.last ?? 1
        let pick = min(max(weightIndex, 0), weights.count - 1)
        let shown = compact ? [pick] : Array(weights.indices)
        return VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            if !compact {
                Text("use your \(Kettlebell.label(pick)) bell").font(Theme.font(22, .light))
            }
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(shown, id: \.self) { i in
                    VStack(spacing: 4) {
                        BellIcon(size: 22 + 34 * weights[i] / heaviest)
                            .foregroundStyle(i == pick ? Theme.signal : Theme.hair)
                        Text(Kettlebell.label(i))
                            .font(Theme.font(12, i == pick ? .semibold : .regular))
                            .foregroundStyle(i == pick ? Theme.ink : Theme.soft)
                    }
                }
            }
        }
    }

    private var bell: some View {
        VStack(spacing: 3) {
            // Handle and frame top.
            RoundedRectangle(cornerRadius: 22)
                .stroke(Theme.ink, lineWidth: 9)
                .frame(width: 92, height: 58)
                .mask(Rectangle().frame(height: 58).offset(y: -6))
            Capsule().fill(Theme.ink).frame(width: 120, height: 12)
            ForEach(Kettlebell.platesLb.indices, id: \.self) { i in
                let on = i < weightIndex
                ZStack {
                    Capsule()
                        .fill(on ? Theme.signal : Color.clear)
                        .overlay(
                            Capsule().stroke(
                                on ? Theme.ink : Theme.soft,
                                style: StrokeStyle(lineWidth: on ? 1 : 1.5, dash: on ? [] : [4, 3])))
                    Text(String(format: "%g lb", Kettlebell.platesLb[i]))
                        .font(Theme.font(12, .semibold).monospacedDigit())
                        .foregroundStyle(on ? Theme.ink : Theme.soft)
                }
                .frame(width: 140 - CGFloat(abs(i - 2) * 6), height: compact ? 15 : 19)
            }
            Capsule().fill(Theme.soft).frame(width: 110, height: 8)
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text("Orange plates lift with the bell")
            } icon: {
                Image(systemName: "circle.fill").foregroundStyle(Theme.signal)
            }
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            Label {
                Text("Dashed plates stay in the base")
            } icon: {
                Image(systemName: "circle.dashed")
            }
            .foregroundStyle(Theme.soft)
            .fixedSize(horizontal: false, vertical: true)
            Text("Frame alone is \(Kettlebell.label(0)). Check the dial clicks fully into place before you lift.")
                .font(Theme.font(14))
                .foregroundStyle(Theme.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.font(15))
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
