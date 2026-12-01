import Foundation

/// One move in a workout you built yourself.
struct CustomItem: Codable, Identifiable {
    var id = UUID()
    var exerciseID: String
    var sets: Int
    /// Reps, or seconds when the exercise is `timed`.
    var amount: Int
    /// Dial index on the bell; nil for bodyweight and mobility moves.
    var weightIndex: Int?

    /// nil when the move was removed from the library since the workout was saved.
    var exercise: Exercise? { Library.all.first { $0.id == exerciseID } }

    /// A new item with sensible defaults: your current weight for the move (or its starting weight) and the bottom of its rep range.
    init(_ e: Exercise, progress: [String: ExerciseProgress]) {
        exerciseID = e.id
        sets = e.category == .mobility ? 1 : 2
        amount = e.repRange.lowerBound
        weightIndex = e.kind == .bell ? (progress[e.id]?.weightIndex ?? Kettlebell.startIndex(e.startWeight)) : nil
    }
}

/// A workout you built in the workout builder. Starts like any other workout and is logged as an extra session.
struct CustomWorkout: Codable, Identifiable {
    var id = UUID()
    var name: String
    var items: [CustomItem]

    /// Items whose move still exists, first use of each move only (a session shows each move once).
    private var liveItems: [(item: CustomItem, exercise: Exercise)] {
        var seen = Set<String>()
        return items.compactMap { item in
            guard let e = item.exercise, seen.insert(e.id).inserted else { return nil }
            return (item, e)
        }
    }

    func session() -> Session {
        let live = liveItems
        let hasBell = live.contains { $0.exercise.kind == .bell }
        return Session(
            id: "C-\(id.uuidString)",
            title: name,
            kind: hasBell ? .strength : .mobility,
            items: live.map { item, e in
                SessionItem(
                    exerciseID: e.id,
                    sets: item.sets,
                    reps: e.timed ? nil : item.amount,
                    seconds: e.timed ? item.amount : nil,
                    perSide: e.perSide,
                    weightIndex: e.kind == .bell ? (item.weightIndex ?? Kettlebell.startIndex(e.startWeight)) : nil,
                    restSeconds: e.kind == .bell ? 45 : 20
                )
            }
        )
    }

    /// Rough running time: about 3 s a rep, the rest between sets, and 15 s to get into each move.
    var estimatedMinutes: Int {
        let seconds = liveItems.reduce(0) { total, entry in
            let (item, e) = entry
            let sides = e.perSide ? 2 : 1
            let work = e.timed ? item.amount : item.amount * 3
            let rest = e.kind == .bell ? 45 : 20
            return total + 15 + item.sets * (work * sides + rest)
        }
        return max(1, Int((Double(seconds) / 60).rounded()))
    }
}
