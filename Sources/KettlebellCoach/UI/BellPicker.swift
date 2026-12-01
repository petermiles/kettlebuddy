import SwiftUI

/// Pick which separate kettlebells you own: tap common sizes on or off, or add any other weight.
struct BellPicker: View {
    let store: Store
    @State private var other = ""

    private var equipment: Equipment { store.settings.equipment }

    var body: some View {
        let unit = equipment.unit
        let sizes = Array(Set(Equipment.commonSizes(unit) + equipment.bells)).sorted()
        VStack(alignment: .leading, spacing: 10) {
            Text("Tap the bells you have").font(.subheadline.bold())
            FlowRow(spacing: 8) {
                ForEach(sizes, id: \.self) { w in
                    let owned = equipment.bells.contains(w)
                    Button { toggle(w) } label: {
                        Text(Self.format(w, unit))
                            .font(.callout.weight(owned ? .bold : .regular))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(owned ? Color.orange : Color.secondary.opacity(0.15), in: Capsule())
                            .foregroundStyle(owned ? Color.black : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Self.format(w, unit)) bell")
                    .accessibilityAddTraits(owned ? .isSelected : [])
                }
            }
            HStack {
                TextField("Other weight", text: $other, prompt: Text("Other weight"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 130)
                    .onSubmit(addOther)
                Text(unit.rawValue).foregroundStyle(.secondary)
                Button("Add", action: addOther).disabled(parsedOther == nil)
            }
        }
    }

    private var parsedOther: Double? {
        Double(other.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 && $0 < 500 ? $0 : nil }
    }

    private func toggle(_ w: Double) {
        store.updateSettings {
            if let i = $0.equipment.bells.firstIndex(of: w) { $0.equipment.bells.remove(at: i) } else { $0.equipment.bells.append(w) }
        }
    }

    private func addOther() {
        guard let w = parsedOther else { return }
        store.updateSettings { if !$0.equipment.bells.contains(w) { $0.equipment.bells.append(w) } }
        other = ""
    }

    static func format(_ w: Double, _ unit: Equipment.Unit) -> String {
        (w == w.rounded() ? "\(Int(w))" : String(format: "%.1f", w)) + " " + unit.rawValue
    }
}

/// Lays children out left to right, wrapping onto new rows.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews) {
            var x = bounds.minX
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func arrange(width: CGFloat, _ subviews: Subviews) -> [(items: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [Int], width: CGFloat, height: CGFloat)] = []
        var current: (items: [Int], width: CGFloat, height: CGFloat) = ([], 0, 0)
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            let needed = current.items.isEmpty ? size.width : current.width + spacing + size.width
            if needed > width, !current.items.isEmpty {
                rows.append(current)
                current = ([i], size.width, size.height)
            } else {
                current = (current.items + [i], needed, max(current.height, size.height))
            }
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}
