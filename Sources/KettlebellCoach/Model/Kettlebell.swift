import Foundation

/// Yes4All adjustable kettlebell (7.8-40 lb): a 7.8 lb frame plus six plates.
/// The dial picks how many plates the frame carries, counted from the top (under the handle).
enum Kettlebell {
    static let frameLb = 7.8
    /// Plate weights, top (just under the handle) to bottom.
    static let platesLb: [Double] = [4.6, 5.5, 6.0, 6.0, 5.5, 4.6]

    /// Dial settings: index 0 = frame only, index 6 = every plate.
    static let settings: [Double] = (0...platesLb.count).map { count in
        ((frameLb + platesLb.prefix(count).reduce(0, +)) * 10).rounded() / 10
    }

    static var maxIndex: Int { platesLb.count }

    static func weight(_ index: Int) -> Double {
        settings[min(max(index, 0), maxIndex)]
    }

    static func label(_ index: Int) -> String {
        let w = weight(index)
        return w == w.rounded() ? "\(Int(w)) lb" : String(format: "%.1f lb", w)
    }
}
