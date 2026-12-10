import Foundation

enum PainArea: String, Codable, CaseIterable, Identifiable {
    case neck, upperBack, shoulders, chest, core, arms, wrists, lowerBack, hips, thighs, hamstrings, knees, calvesAnkles

    var id: String { rawValue }

    var label: String {
        switch self {
        case .neck: "Neck"
        case .upperBack: "Upper back"
        case .shoulders: "Shoulders"
        case .wrists: "Wrists / hands"
        case .lowerBack: "Lower back"
        case .hips: "Hips / glutes"
        case .thighs: "Thighs"
        case .chest: "Chest"
        case .core: "Abs / core"
        case .arms: "Arms"
        case .hamstrings: "Hamstrings"
        case .knees: "Knees"
        case .calvesAnkles: "Calves / ankles"
        }
    }

    /// One side of the area: "Left knee", "Neck, left side".
    func label(_ side: Side) -> String {
        switch self {
        case .neck, .upperBack, .chest, .core, .lowerBack: "\(label), \(side.rawValue) side"
        case .shoulders: "\(side.label) shoulder"
        case .arms: "\(side.label) arm"
        case .wrists: "\(side.label) wrist / hand"
        case .hips: "\(side.label) hip / glute"
        case .thighs: "\(side.label) thigh"
        case .hamstrings: "\(side.label) hamstring"
        case .knees: "\(side.label) knee"
        case .calvesAnkles: "\(side.label) calf / ankle"
        }
    }
}

/// The body's own left or right (not the viewer's).
enum Side: String, Codable, CaseIterable {
    case left, right

    var label: String { self == .left ? "Left" : "Right" }
}

enum Energy: String, Codable, CaseIterable {
    case good, okay, low

    var label: String {
        switch self {
        case .good: "Good"
        case .okay: "Okay"
        case .low: "Low / tired"
        }
    }
}

/// How your body feels at the start of a training day.
struct CheckIn: Codable {
    static let levels = ["None", "Mild", "Moderate", "Severe"]

    let day: String
    var energy: Energy = .okay
    /// Pain 1 mild, 2 moderate, 3 severe, keyed by "area.side" (e.g. "knees.left"). Check-ins saved before
    /// sides existed use the bare area for both sides. Missing = no pain.
    var pain: [String: Int] = [:]
    /// Sharp, shooting, numb or tingling pain anywhere.
    var nerve = false
    var note = ""
    var at = Date()

    static func key(_ area: PainArea, _ side: Side) -> String { "\(area.rawValue).\(side.rawValue)" }

    func level(_ area: PainArea, _ side: Side) -> Int {
        max(pain[area.rawValue] ?? 0, pain[Self.key(area, side)] ?? 0)
    }

    /// The worse side.
    func level(_ area: PainArea) -> Int { max(level(area, .left), level(area, .right)) }

    mutating func setLevel(_ area: PainArea, _ side: Side, _ level: Int) {
        // An old both-sides entry splits first, so the other side keeps its level.
        if let both = pain.removeValue(forKey: area.rawValue) {
            for s in Side.allCases { pain[Self.key(area, s)] = both }
        }
        pain[Self.key(area, side)] = level == 0 ? nil : level
    }

    /// "left knee", or "knees" when both sides hurt.
    func place(_ area: PainArea) -> String {
        let l = level(area, .left), r = level(area, .right)
        let name = area.label.lowercased()
        if min(l, r) > 0 || l == r { return name }
        return area.label(l > r ? .left : .right).lowercased()
    }

    var summary: String {
        var parts: [String] = []
        for area in PainArea.allCases {
            let l = level(area, .left), r = level(area, .right)
            let name = area.label.lowercased()
            if l == r {
                if l > 0 { parts.append("\(name) (\(Self.levels[l].lowercased()))") }
                continue
            }
            for (side, lvl) in [(Side.left, l), (.right, r)] where lvl > 0 {
                parts.append("\(area.label(side).lowercased()) (\(Self.levels[lvl].lowercased()))")
            }
        }
        let pain = parts.isEmpty ? "no pain" : parts.joined(separator: ", ")
        return "Energy \(energy.label.lowercased()), \(pain)\(nerve ? ", sharp or nerve-like pain" : "")"
    }
}

/// Adjusts a day's sessions to today's check-in and the last few days.
enum Tailor {
    /// Body areas each move puts load on.
    static let loads: [String: [PainArea]] = [
        Library.deadlift.id: [.lowerBack, .hamstrings, .hips],
        Library.swing.id: [.lowerBack, .hamstrings, .hips, .shoulders, .wrists, .core],
        Library.gobletSquat.id: [.knees, .thighs, .hips, .wrists],
        Library.row.id: [.shoulders, .upperBack, .neck, .wrists, .lowerBack, .arms],
        Library.suitcaseMarch.id: [.shoulders, .wrists, .neck, .core, .arms],
        Library.hingeDrill.id: [.lowerBack],
        Library.hipFlexorStretch.id: [.knees],
        Library.ankleRock.id: [.knees],
    ]

    /// Pain areas loaded by an exercise's main and helping muscles (for moves not listed in `loads`).
    static func areas(forMuscles exerciseID: String) -> [PainArea] {
        guard let e = Library.all.first(where: { $0.id == exerciseID }) else { return [] }
        let map: [Muscle: PainArea] = [
            .neck: .neck, .traps: .neck, .frontDelts: .shoulders, .rearDelts: .shoulders, .chest: .chest,
            .biceps: .arms, .triceps: .arms, .forearms: .wrists, .upperBack: .upperBack, .lowerBack: .lowerBack,
            .abs: .core, .obliques: .core, .glutes: .hips, .hipAbductors: .hips, .adductors: .thighs,
            .quads: .thighs, .hamstrings: .hamstrings, .calves: .calvesAnkles,
        ]
        var areas = (e.primary + e.secondary).compactMap { map[$0] }
        if e.category == .squat { areas.append(.knees) }
        return Array(Set(areas))
    }

    /// Leg mobility moves that help each sore area.
    static let helps: [PainArea: [String]] = [
        .thighs: [Library.quadStretch.id, Library.hipFlexorStretch.id],
        .hips: [Library.hipFlexorStretch.id],
        .hamstrings: [Library.hamstringStretch.id],
        .calvesAnkles: [Library.calfStretch.id, Library.ankleRock.id],
        .lowerBack: [Library.hipFlexorStretch.id, Library.hamstringStretch.id],
        .knees: [Library.calfStretch.id, Library.quadStretch.id],
    ]

    /// Areas a mobility move eases: its muscles plus any area whose `helps` list names it.
    static func eases(_ exerciseID: String) -> Set<PainArea> {
        Set(areas(forMuscles: exerciseID)).union(helps.filter { $0.value.contains(exerciseID) }.keys)
    }

    static func apply(_ sessions: inout [Session], checkIn: CheckIn?, history: [CheckIn], yesterday: [SessionRecord], seed: Int) -> [String] {
        var notes: [String] = []
        guard let checkIn else { return notes }

        /// Worst pain among the areas a move loads, on one side or (side nil) the worse side.
        func level(_ exerciseID: String, side: Side? = nil) -> (Int, PainArea?) {
            func lvl(_ area: PainArea) -> Int { side.map { checkIn.level(area, $0) } ?? checkIn.level(area) }
            let areas = loads[exerciseID] ?? Self.areas(forMuscles: exerciseID)
            let worst = areas.max { lvl($0) < lvl($1) }
            return (worst.map(lvl) ?? 0, worst)
        }

        /// For a per-side move with one side at moderate or worse and the other below: the side that can still work.
        func workingSide(_ item: SessionItem) -> Side? {
            guard item.perSide else { return nil }
            let l = level(item.exerciseID, side: .left).0, r = level(item.exerciseID, side: .right).0
            if l >= 2, r < 2 { return .right }
            if r >= 2, l < 2 { return .left }
            return nil
        }

        /// Usable today: nothing it loads is moderate or worse (for a per-side move, on at least one side).
        func usable(_ item: SessionItem) -> Bool { level(item.exerciseID).0 < 2 || workingSide(item) != nil }

        var noted = Set<String>()
        func note(_ key: String, _ text: String) {
            if noted.insert(key).inserted { notes.append(text) }
        }

        /// Per-side moves: only the working side when the other hurts, or an extra set on a mildly sore side
        /// for a stretch that eases it.
        func fitSides(_ item: inout SessionItem) {
            guard item.perSide else { return }
            let name = item.exercise.name
            if let side = workingSide(item) {
                item.onlySide = side
                let (_, area) = level(item.exerciseID, side: side == .left ? .right : .left)
                note("side\(item.exerciseID)", "\(name): \(side.rawValue) side only today (\(area.map { checkIn.place($0) } ?? "other side") pain).")
                return
            }
            guard item.exercise.kind == .mobility else { return }
            for area in eases(item.exerciseID).sorted(by: { $0.rawValue < $1.rawValue }) {
                let l = checkIn.level(area, .left), r = checkIn.level(area, .right)
                guard max(l, r) == 1, min(l, r) == 0 else { continue }
                let side: Side = l > r ? .left : .right
                item.extraSide = side
                note("extra\(item.exerciseID)", "\(name): an extra set on your \(side.rawValue) side for your \(checkIn.place(area)).")
                return
            }
        }

        // Leg mobility: favour moves for today's sore areas, skip kneeling when knees hurt.
        let sore = PainArea.allCases.filter { checkIn.level($0) > 0 }.sorted { checkIn.level($0) > checkIn.level($1) }
        var preferred: [String] = []
        for area in sore { for id in helps[area] ?? [] where !preferred.contains(id) { preferred.append(id) } }
        let pool = Program.lowerBodyPool.filter(usable)
        preferred.removeAll { id in !pool.contains { $0.exerciseID == id } }
        let choices = preferred.isEmpty ? pool : pool.filter { preferred.contains($0.exerciseID) }
        if !preferred.isEmpty {
            notes.append("Leg mobility today targets your \(sore.prefix(3).map { checkIn.place($0) }.joined(separator: ", ")).")
        }

        let hardYesterday = yesterday.filter(\.feltTooHard).count >= 2
        let trimSet = checkIn.energy == .low || hardYesterday
        if checkIn.energy == .low { notes.append("Low energy: one fewer set in each strength session.") }
        if hardYesterday { notes.append("Yesterday felt too hard twice: one fewer set today.") }
        if checkIn.nerve {
            notes.append("Sharp, shooting, numb or tingling pain: strength work is off today, mobility only. If it keeps happening, see a doctor or physio.")
        }

        var lowerIndex = seed
        for s in sessions.indices {
            if sessions[s].kind == .mobility {
                if !choices.isEmpty, let last = sessions[s].items.indices.last {
                    sessions[s].items[last] = choices[lowerIndex % choices.count]
                    lowerIndex += 1
                }
                continue
            }
            if checkIn.nerve {
                sessions[s] = recovery(sessions[s].id, choices: choices, index: &lowerIndex)
                continue
            }
            sessions[s].items = sessions[s].items.compactMap { item in
                var item = item
                let (lvl, area) = level(item.exerciseID)
                let name = item.exercise.name
                // One side too sore: `fitSides` keeps the move on the other side.
                if lvl >= 3, workingSide(item) == nil {
                    note("drop\(item.exerciseID)", "\(name) is off today (\(checkIn.place(area!)) pain is severe).")
                    return nil
                }
                if lvl == 2, workingSide(item) == nil {
                    item.sets = max(item.sets - 1, 1)
                    if item.reps != nil { item.reps = item.exercise.repRange.lowerBound }
                    if let w = item.weightIndex { item.weightIndex = max(w - 1, 0) }
                    note("light\(item.exerciseID)", "\(name) is lighter today (\(checkIn.place(area!)) pain).")
                } else if trimSet {
                    item.sets = max(item.sets - 1, 1)
                }
                return item
            }
            if sessions[s].items.isEmpty {
                sessions[s] = recovery(sessions[s].id, choices: choices, index: &lowerIndex)
            }
        }
        for s in sessions.indices {
            for i in sessions[s].items.indices { fitSides(&sessions[s].items[i]) }
        }

        // Same area hurting for days: say so.
        let days = [checkIn] + history.filter { $0.day != checkIn.day }.sorted { $0.day > $1.day }
        for area in PainArea.allCases {
            let streak = days.prefix { $0.level(area) >= 2 }.count
            if streak >= 3 {
                notes.append("Your \(checkIn.place(area)) has hurt \(streak) check-ins in a row. If it isn't easing, get it looked at by a doctor or physio.")
            }
        }
        return notes
    }

    private static func recovery(_ id: String, choices: [SessionItem], index: inout Int) -> Session {
        var items = [Program.mobility(Library.catCow), Program.mobility(Library.thoracicRotation, perSide: true)]
        if !choices.isEmpty {
            items.append(choices[index % choices.count])
            if choices.count > 1 { items.append(choices[(index + 1) % choices.count]) }
            index += 2
        }
        return Session(id: id, title: "Recovery mobility", kind: .mobility, items: items)
    }
}
