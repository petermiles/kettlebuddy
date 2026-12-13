import Foundation
import SceneKit

/// `KettlebellCoach --export-web <folder> <golden.json>` writes what the web app (web/) reads, then quits. The Swift
/// sources stay the one place moves, cues, muscles, body maps and mannequin motion are defined:
/// - library.json: every exercise, categories, muscles, pain areas, body map polygons, bells, workouts, tailoring tables.
/// - motion/<id>.json: the mannequin's shapes plus each bone's transform per frame, baked with the app's own IK.
/// - golden.json (its own path, not shipped): plans the Swift program builds for fixed scenarios; `bun run parity` in
///   web/ checks the web port against them.
enum WebExport {
    static let fps = 15.0

    static func run(to folder: URL, golden goldenFile: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(
            at: folder.appendingPathComponent("motion"), withIntermediateDirectories: true)
        try write(library(), to: folder.appendingPathComponent("library.json"))
        let rig = MannequinRig()
        try write(rigShapes(rig), to: folder.appendingPathComponent("motion/rig.json"))
        for e in Library.all {
            try write(motion(e, rig: rig), to: folder.appendingPathComponent("motion/\(e.id).json"))
        }
        try write(golden(), to: goldenFile)
        print("Wrote \(Library.all.count) exercises to \(folder.path)")
    }

    private static func write(_ object: Any, to url: URL) throws {
        let data = try JSONSerialization.data(
            withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
        try data.write(to: url, options: .atomic)
    }

    /// Four decimals, written as such (JSONSerialization prints a Double's full binary expansion).
    private static func r(_ v: Double) -> NSDecimalNumber {
        NSDecimalNumber(string: String(format: "%.4f", v))
    }
    private static func r(_ v: Float) -> NSDecimalNumber { r(Double(v)) }
    private static func r(_ v: CGFloat) -> NSDecimalNumber { r(Double(v)) }
    /// Thousandths as an integer: baked frames are millimetres and quaternion components × 1000.
    private static func milli(_ v: Float) -> Int { Int((v * 1000).rounded()) }

    private static func encoded<T: Encodable>(_ value: T) -> Any {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        let data = try! e.encode(value)
        return try! JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    // MARK: Library

    private static func kind(_ k: ExerciseKind) -> String {
        switch k {
        case .bell: "bell"
        case .bodyweight: "bodyweight"
        case .mobility: "mobility"
        }
    }

    private static func library() -> [String: Any] {
        let exercises: [[String: Any]] = Library.all.map { e in
            var o: [String: Any] = [
                "id": e.id, "name": e.name, "kind": kind(e.kind), "why": e.why,
                "setup": e.setup, "cues": e.cues, "mistakes": e.mistakes, "safety": e.safety,
                "focus": e.focus.map(\.rawValue), "startWeight": e.startWeight,
                "repRange": [e.repRange.lowerBound, e.repRange.upperBound], "repStep": e.repStep,
                "category": String(describing: e.category), "level": e.level.rawValue,
                "primary": e.primary.map(\.rawValue), "secondary": e.secondary.map(\.rawValue),
                "introWeek": e.introWeek, "perSide": e.perSide, "timed": e.timed,
                "muscleAreas": PainArea.allCases.filter(Tailor.areas(forMuscles: e.id).contains)
                    .map(\.rawValue),
            ]
            if let v = Videos.youtubeID(for: e.id) { o["video"] = v }
            if let p = Photos.datasetIDs[e.id] { o["photos"] = p }
            return o
        }
        func bodyMap(_ muscles: [BodyMapData.Muscle]) -> [[String: Any]] {
            muscles.map { m in
                var o: [String: Any] = ["name": m.name, "polygons": m.polygons]
                if let a = m.area { o["area"] = a.rawValue }
                return o
            }
        }
        return [
            "exercises": exercises,
            "categories": ExerciseCategory.allCases.map {
                ["key": String(describing: $0), "label": $0.rawValue]
            },
            "muscles": Muscle.allCases.map {
                [
                    "key": $0.rawValue, "label": $0.label,
                    "regions": (MuscleMapView.regions[$0] ?? []).sorted(),
                ]
            },
            "painAreas": PainArea.allCases.map {
                [
                    "key": $0.rawValue, "label": $0.label, "left": $0.label(.left),
                    "right": $0.label(.right),
                ]
            },
            "bodyMap": [
                "front": bodyMap(BodyMapData.front), "back": bodyMap(BodyMapData.back),
                "frontHeight": 1955, "backHeight": 2200,
            ],
            "kettlebell": [
                "frameLb": Kettlebell.frameLb, "platesLb": Kettlebell.platesLb,
                "dialLb": Kettlebell.dialLb,
                "commonSizes": [
                    "lb": Equipment.commonSizes(.lb), "kg": Equipment.commonSizes(.kg),
                ],
            ],
            "workouts": Program.workouts.map {
                ["id": $0.id, "title": $0.title, "blurb": $0.blurb, "codes": $0.codes]
            },
            "tailor": [
                "loads": Tailor.loads.mapValues { $0.map(\.rawValue) },
                "helps": Dictionary(
                    uniqueKeysWithValues: Tailor.helps.map { ($0.key.rawValue, $0.value) }),
            ],
        ]
    }

    // MARK: Mannequin

    private static func color(_ contents: Any?) -> [NSDecimalNumber] {
        guard let c = (contents as? NSColor)?.usingColorSpace(.sRGB) else {
            return [r(0.5), r(0.5), r(0.5), r(1.0)]
        }
        return [r(c.redComponent), r(c.greenComponent), r(c.blueComponent), r(c.alphaComponent)]
    }

    private static func number(_ contents: Any?, _ fallback: Double) -> Double {
        (contents as? NSNumber)?.doubleValue ?? fallback
    }

    /// Each bone's shapes, positioned in the bone's own frame.
    private static func rigShapes(_ rig: MannequinRig) -> [String: Any] {
        func shapes(_ bone: SCNNode) -> [[String: Any]] {
            bone.childNodes.compactMap { n -> [String: Any]? in
                guard let g = n.geometry, let m = g.firstMaterial else { return nil }
                var shape: [String: Any]
                switch g {
                case let c as SCNCapsule:
                    shape = [
                        "type": "capsule", "radius": r(Double(c.capRadius)),
                        "height": r(Double(c.height)),
                    ]
                case let s as SCNSphere: shape = ["type": "sphere", "radius": r(Double(s.radius))]
                case let b as SCNBox:
                    shape = [
                        "type": "box",
                        "size": [r(Double(b.width)), r(Double(b.height)), r(Double(b.length))],
                        "chamfer": r(Double(b.chamferRadius)),
                    ]
                case let t as SCNTorus:
                    shape = [
                        "type": "torus", "ring": r(Double(t.ringRadius)),
                        "pipe": r(Double(t.pipeRadius)),
                    ]
                case let c as SCNCylinder:
                    shape = [
                        "type": "cylinder", "radius": r(Double(c.radius)),
                        "height": r(Double(c.height)),
                    ]
                default: return nil
                }
                let q = n.simdOrientation
                shape["position"] = [r(n.simdPosition.x), r(n.simdPosition.y), r(n.simdPosition.z)]
                shape["quaternion"] = [r(q.imag.x), r(q.imag.y), r(q.imag.z), r(q.real)]
                shape["scale"] = [r(n.simdScale.x), r(n.simdScale.y), r(n.simdScale.z)]
                shape["color"] = color(m.diffuse.contents)
                shape["metalness"] = r(number(m.metalness.contents, 0))
                shape["roughness"] = r(number(m.roughness.contents, 0.5))
                shape["parts"] = rig.parts(of: m).map(\.rawValue)
                return shape
            }
        }
        return [
            "bones": rig.exportBones.map { ["name": $0.name, "shapes": shapes($0.node)] },
            "fps": fps,
        ]
    }

    private static func prop(_ p: Prop) -> [String: Any] {
        switch p {
        case .chair(let z): ["type": "chair", "z": z]
        case .wall(let z): ["type": "wall", "z": z]
        case .sideWall(let x): ["type": "sideWall", "x": x]
        case .desk(let x, let z): ["type": "desk", "x": x, "z": z]
        case .step(let at, let height):
            ["type": "step", "at": [at.x, at.y, at.z], "height": height]
        }
    }

    /// One frame per 1/fps of the loop: every bone's world position and orientation (x, y, z, qx, qy, qz, qw in
    /// thousandths, flattened in `exportBones` order), and whether the bell shows.
    private static func motion(_ e: Exercise, rig: MannequinRig) -> [String: Any] {
        let m = e.motion
        let count = m.keyframes.count > 1 ? max(Int((m.cycle * fps).rounded(.up)), 1) : 1
        var frames: [[Int]] = []
        var bell: [Bool] = []
        for k in 0..<count {
            let (pose, _) = m.sample(at: Double(k) / fps)
            rig.apply(pose)
            var row: [Int] = []
            for (_, node) in rig.exportBones {
                let p = node.simdWorldPosition
                let q = node.simdWorldOrientation
                row += [
                    milli(p.x), milli(p.y), milli(p.z), milli(q.imag.x), milli(q.imag.y),
                    milli(q.imag.z), milli(q.real),
                ]
            }
            frames.append(row)
            bell.append(rig.bellVisible)
        }
        return [
            "id": e.id, "fps": fps, "cycle": m.cycle, "frames": frames, "bell": bell,
            "keyframes": m.keyframes.map { ["hold": $0.hold, "move": $0.move, "label": $0.label] },
            "props": m.props.map(prop), "focus": e.focus.map(\.rawValue),
        ]
    }

    // MARK: Golden plans

    private static func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private static func item(_ i: SessionItem) -> [String: Any] {
        var o: [String: Any] = [
            "exerciseID": i.exerciseID, "sets": i.sets, "perSide": i.perSide,
            "restSeconds": i.restSeconds,
        ]
        if let v = i.reps { o["reps"] = v }
        if let v = i.seconds { o["seconds"] = v }
        if let v = i.onlySide { o["onlySide"] = v.rawValue }
        if let v = i.extraSide { o["extraSide"] = v.rawValue }
        if let v = i.weightIndex { o["weightIndex"] = v }
        return o
    }

    private static func session(_ s: Session) -> [String: Any] {
        ["id": s.id, "title": s.title, "kind": s.kind.rawValue, "items": s.items.map(item)]
    }

    private struct Scenario {
        var name: String
        var settings = Settings()
        var start: Date
        var date: Date
        var progress: [String: ExerciseProgress] = [:]
        var checkIn: CheckIn?
        var history: [CheckIn] = []
        var yesterday: [SessionRecord] = []
        var introduced: Set<String> = []
    }

    private static func golden() -> [String: Any] {
        let saved = Program.settings
        defer { Program.settings = saved }
        let mon = day(2026, 12, 14)
        let known: Set<String> = [
            "hinge_drill", "kb_deadlift", "goblet_squat", "supported_row", "suitcase_march",
            "two_hand_swing",
            "romanian_deadlift", "floor_press", "farmer_carry", "dead_bug_bell",
        ]
        var progress: [String: ExerciseProgress] = [:]
        for (id, w, reps) in [
            ("kb_deadlift", 4, 10), ("two_hand_swing", 3, 15), ("goblet_squat", 2, 8),
        ] {
            var p = ExerciseProgress(for: Library.exercise(id))
            p.weightIndex = w
            p.reps = reps
            progress[id] = p
        }

        func check(
            _ d: String, energy: Energy = .okay, pain: [String: Int] = [:], nerve: Bool = false
        ) -> CheckIn {
            CheckIn(day: d, energy: energy, pain: pain, nerve: nerve, note: "", at: mon)
        }
        func record(_ d: String, slot: Int, feedback: [MoveFeedback]) -> SessionRecord {
            SessionRecord(
                day: d, slot: slot, sessionID: "SA", title: "t", kind: .strength, status: .done,
                feedback: feedback, at: mon)
        }

        var kg = Settings()
        kg.equipment = Equipment(kind: .separate, unit: .kg, bells: [8, 12, 16, 20])
        kg.scheduleMode = .exactTimes
        kg.exactTimes = [480, 600, 720, 840, 960, 1080]
        kg.excluded = ["kb_deadlift", "chin_tuck", "hamstring_stretch"]
        var dense = Settings()
        dense.intervalMinutes = 30
        dense.startMinute = 7 * 60
        dense.endMinute = 18 * 60

        let scenarios = [
            Scenario(name: "week 1, no check-in", start: mon, date: mon),
            Scenario(
                name: "week 3, known moves", start: mon, date: day(2026, 12, 29),
                progress: progress, introduced: known),
            Scenario(
                name: "low energy, back and left knee", start: mon, date: day(2026, 12, 15),
                progress: progress,
                checkIn: check(
                    "2026-12-15", energy: .low, pain: ["lowerBack": 2, "knees.left": 3]),
                history: [
                    check("2026-12-14", pain: ["lowerBack": 2]),
                    check("2026-12-11", pain: ["lowerBack": 3]),
                ], introduced: known),
            Scenario(
                name: "nerve pain", start: mon, date: day(2026, 12, 16),
                checkIn: check("2026-12-16", pain: ["neck": 1], nerve: true)),
            Scenario(
                name: "mobility-only Wednesday", start: mon, date: day(2026, 12, 23),
                introduced: known),
            Scenario(
                name: "kg bells, exact times, exclusions", settings: kg, start: mon,
                date: day(2026, 12, 31), progress: progress, introduced: known),
            Scenario(
                name: "too hard yesterday", start: mon, date: day(2026, 12, 15),
                checkIn: check("2026-12-15"),
                yesterday: [
                    record(
                        "2026-12-14", slot: 1,
                        feedback: [
                            MoveFeedback(exerciseID: "kb_deadlift", rating: .tooHard, change: .both)
                        ]),
                    record(
                        "2026-12-14", slot: 4,
                        feedback: [
                            MoveFeedback(
                                exerciseID: "supported_row", rating: .tooHard, change: .reps)
                        ]),
                ]),
            Scenario(
                name: "week 6 swing cap, 30 min", settings: dense, start: mon,
                date: day(2027, 1, 19), progress: progress, introduced: known),
            Scenario(
                name: "one side sore", start: mon, date: day(2026, 12, 17), progress: progress,
                checkIn: check(
                    "2026-12-17",
                    pain: ["shoulders.left": 2, "hamstrings.right": 1, "calvesAnkles.left": 1]),
                introduced: known),
            Scenario(name: "rest day", start: mon, date: day(2026, 12, 19)),
        ]

        let plans: [[String: Any]] = scenarios.map { s in
            Program.settings = s.settings
            let plan = Program.plan(
                for: s.date, start: s.start, progress: s.progress, checkIn: s.checkIn,
                history: s.history,
                yesterday: s.yesterday, introduced: s.introduced)
            let week = Program.programWeek(start: s.start, on: s.date)
            var input: [String: Any] = [
                "settings": encoded(s.settings), "start": Store.dayKey(s.start),
                "date": Store.dayKey(s.date),
                "progress": encoded(s.progress), "history": encoded(s.history),
                "yesterday": encoded(s.yesterday),
                "introduced": s.introduced.sorted(),
            ]
            if let c = s.checkIn { input["checkIn"] = encoded(c) }
            return [
                "name": s.name, "input": input,
                "slots": plan.slots.map {
                    ["index": $0.index, "minute": $0.minute, "session": session($0.session)]
                },
                "notes": plan.notes,
                "extras": plan.slots.map { slot in
                    Program.extra(
                        after: slot.session, week: week, introduced: s.introduced,
                        progress: s.progress
                    ).map(item) as Any? ?? NSNull()
                },
            ]
        }

        Program.settings = Settings()
        let at = day(2026, 12, 30, hour: 15)
        let pain = check("2026-12-30", pain: ["wrists.right": 2, "thighs": 1])
        let workouts: [[String: Any]] = Program.workouts.map { w in
            var sessions = [Program.session(for: w, start: mon, progress: progress, date: at)]
            let plain = session(sessions[0])
            let notes = Tailor.apply(&sessions, checkIn: pain, history: [], yesterday: [], seed: 0)
            return ["id": w.id, "session": plain, "tailored": session(sessions[0]), "notes": notes]
        }

        let bells = [
            Equipment(), Equipment(kind: .separate, unit: .kg, bells: [8, 12, 16, 24]),
            Equipment(kind: .separate, unit: .lb, bells: [15, 25, 35]),
        ]
        let nearest: [[String: Any]] = bells.map { e in
            [
                "equipment": encoded(e),
                "indexes": stride(from: 5.0, through: 60, by: 2.5).map {
                    Kettlebell.index(nearestPounds: $0, in: e)
                },
            ]
        }

        return [
            "plans": plans, "workouts": workouts,
            "workoutDate": ISO8601DateFormatter().string(from: at),
            "workoutCheckIn": encoded(pain), "nearest": nearest,
        ]
    }
}
