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
    /// PainArea raw value → 1 mild, 2 moderate, 3 severe. Missing = no pain.
    var pain: [String: Int] = [:]
    /// Sharp, shooting, numb or tingling pain anywhere.
    var nerve = false
    var note = ""
    var at = Date()

    func level(_ area: PainArea) -> Int { pain[area.rawValue] ?? 0 }

    var summary: String {
        let areas = PainArea.allCases.filter { level($0) > 0 }.map { "\($0.label.lowercased()) (\(Self.levels[level($0)].lowercased()))" }
        let pain = areas.isEmpty ? "no pain" : areas.joined(separator: ", ")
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

    static func apply(_ sessions: inout [Session], checkIn: CheckIn?, history: [CheckIn], yesterday: [SessionRecord], seed: Int) -> [String] {
        var notes: [String] = []
        guard let checkIn else { return notes }

        func level(_ exerciseID: String) -> (Int, PainArea?) {
            let areas = loads[exerciseID] ?? Self.areas(forMuscles: exerciseID)
            let worst = areas.max { checkIn.level($0) < checkIn.level($1) }
            return (worst.map { checkIn.level($0) } ?? 0, worst)
        }

        // Leg mobility: favour moves for today's sore areas, skip kneeling when knees hurt.
        let sore = PainArea.allCases.filter { checkIn.level($0) > 0 }.sorted { checkIn.level($0) > checkIn.level($1) }
        var preferred: [String] = []
        for area in sore { for id in helps[area] ?? [] where !preferred.contains(id) { preferred.append(id) } }
        preferred.removeAll { level($0).0 >= 2 }
        let pool = Program.lowerBodyPool.filter { level($0.exerciseID).0 < 2 }
        let choices = preferred.isEmpty ? pool : pool.filter { preferred.contains($0.exerciseID) }
        if !preferred.isEmpty {
            notes.append("Leg mobility today targets your \(sore.prefix(3).map { $0.label.lowercased() }.joined(separator: ", ")).")
        }

        let hardYesterday = yesterday.filter { $0.rating == .tooHard }.count >= 2
        let trimSet = checkIn.energy == .low || hardYesterday
        if checkIn.energy == .low { notes.append("Low energy: one fewer set in each strength session.") }
        if hardYesterday { notes.append("Yesterday felt too hard twice: one fewer set today.") }
        if checkIn.nerve {
            notes.append("Sharp, shooting, numb or tingling pain: strength work is off today, mobility only. If it keeps happening, see a doctor or physio.")
        }

        var lowerIndex = seed
        var noted = Set<String>()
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
                if lvl >= 3 {
                    if noted.insert("drop\(item.exerciseID)").inserted {
                        notes.append("\(name) is off today (\(area!.label.lowercased()) pain is severe).")
                    }
                    return nil
                }
                if lvl == 2 {
                    item.sets = max(item.sets - 1, 1)
                    if item.reps != nil { item.reps = item.exercise.repRange.lowerBound }
                    if let w = item.weightIndex { item.weightIndex = max(w - 1, 0) }
                    if noted.insert("light\(item.exerciseID)").inserted {
                        notes.append("\(name) is lighter today (\(area!.label.lowercased()) pain).")
                    }
                } else if trimSet {
                    item.sets = max(item.sets - 1, 1)
                }
                return item
            }
            if sessions[s].items.isEmpty {
                sessions[s] = recovery(sessions[s].id, choices: choices, index: &lowerIndex)
            }
        }

        // Same area hurting for days: say so.
        let days = [checkIn] + history.filter { $0.day != checkIn.day }.sorted { $0.day > $1.day }
        for area in PainArea.allCases {
            let streak = days.prefix { $0.level(area) >= 2 }.count
            if streak >= 3 {
                notes.append("Your \(area.label.lowercased()) has hurt \(streak) check-ins in a row. If it isn't easing, get it looked at by a doctor or physio.")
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
