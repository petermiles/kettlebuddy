import Foundation

/// The kettlebells you own: the Yes4All adjustable bell, or a set of separate bells.
struct Equipment: Codable, Equatable {
    enum Kind: String, Codable, CaseIterable {
        case adjustable, separate

        var label: String {
            switch self {
            case .adjustable: "Yes4All adjustable (7.8-40 lb)"
            case .separate: "Separate kettlebells"
            }
        }
    }

    enum Unit: String, Codable, CaseIterable { case lb, kg }

    var kind = Kind.adjustable
    /// Unit of `bells`.
    var unit = Unit.lb
    /// Weights of your separate bells, in `unit`.
    var bells: [Double] = []

    /// Switches the unit, converting your bells to the nearest half unit.
    mutating func convert(to newUnit: Unit) {
        guard newUnit != unit else { return }
        let factor = newUnit == .kg ? 1 / 2.20462 : 2.20462
        bells = bells.map { ($0 * factor * 2).rounded() / 2 }
        unit = newUnit
    }

    /// Common sizes to pick from.
    static func commonSizes(_ unit: Unit) -> [Double] {
        unit == .kg ? [4, 6, 8, 10, 12, 14, 16, 20, 24, 28, 32] : [5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 53, 60, 70]
    }
}

/// Bell weights the app can use, from your equipment (`Program.settings.equipment`). A "weight index" is a
/// position in `settings`, lightest first: a dial setting on the adjustable bell, or one of your separate bells.
enum Kettlebell {
    /// Yes4All adjustable kettlebell (7.8-40 lb): a 7.8 lb frame plus six plates. The dial picks how many
    /// plates the frame carries, counted from the top (under the handle).
    static let frameLb = 7.8
    /// Plate weights, top (just under the handle) to bottom.
    static let platesLb: [Double] = [4.6, 5.5, 6.0, 6.0, 5.5, 4.6]
    /// Dial settings: index 0 = frame only, index 6 = every plate.
    static let dialLb: [Double] = (0...platesLb.count).map { count in
        ((frameLb + platesLb.prefix(count).reduce(0, +)) * 10).rounded() / 10
    }

    static var equipment: Equipment { Program.settings.equipment }

    /// True when you use the adjustable bell (also while the separate-bell list is still empty).
    static var isAdjustable: Bool { isAdjustable(equipment) }
    static func isAdjustable(_ e: Equipment) -> Bool { e.kind == .adjustable || e.bells.isEmpty }

    static var unit: Equipment.Unit { isAdjustable ? .lb : equipment.unit }

    /// Available weights in `unit`, lightest first.
    static var settings: [Double] { weights(equipment) }
    static func weights(_ e: Equipment) -> [Double] {
        isAdjustable(e) ? dialLb : Array(Set(e.bells)).sorted()
    }

    static var maxIndex: Int { settings.count - 1 }

    /// Weight at `index`, in `unit`.
    static func weight(_ index: Int) -> Double {
        let s = settings
        return s[min(max(index, 0), s.count - 1)]
    }

    /// Weight at `index` in pounds, for any equipment.
    static func pounds(_ index: Int, in e: Equipment) -> Double {
        let s = weights(e)
        let w = s[min(max(index, 0), s.count - 1)]
        return isAdjustable(e) || e.unit == .lb ? w : w * 2.20462
    }

    static func label(_ index: Int) -> String { format(weight(index)) }

    static func format(_ w: Double) -> String {
        let n = w == w.rounded() ? "\(Int(w))" : String(format: "%.1f", w)
        return "\(n) \(unit.rawValue)"
    }

    /// The index in `e` whose weight is closest to `lb` pounds (the lighter one on a tie).
    static func index(nearestPounds lb: Double, in e: Equipment = equipment) -> Int {
        weights(e).indices.min { a, b in
            let da = abs(pounds(a, in: e) - lb), db = abs(pounds(b, in: e) - lb)
            return da == db ? a < b : da < db
        } ?? 0
    }

    /// Exercises give their starting weight as a Yes4All dial position; this is the nearest bell you own.
    static func startIndex(_ dialIndex: Int) -> Int {
        index(nearestPounds: dialLb[min(max(dialIndex, 0), dialLb.count - 1)])
    }

    /// What to do before a move at `index`: set the dial, or pick up one of your bells.
    static func setUpText(_ index: Int, next: Bool = false) -> String {
        let verb = isAdjustable ? "change the dial to" : "grab the"
        let noun = isAdjustable ? "" : " bell"
        let text = "\(next ? "Next: " : "")\(verb) \(label(index))\(noun)"
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
