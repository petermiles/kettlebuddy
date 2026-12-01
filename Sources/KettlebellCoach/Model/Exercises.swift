import Foundation

enum ExerciseKind {
    case bell, bodyweight, mobility
}

/// Movement pattern, used to group the library and to pick a move for each role in a strength session.
enum ExerciseCategory: String, CaseIterable {
    case hinge = "Hinges", ballistic = "Swings & ballistics", squat = "Squats & lunges", push = "Push",
         pull = "Pull & arms", core = "Core", carry = "Carries", fullBody = "Full body", mobility = "Mobility"
}

enum ExerciseLevel: Int, Comparable, CaseIterable {
    case beginner = 1, intermediate, advanced
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    var label: String { ["", "Beginner", "Intermediate", "Advanced"][rawValue] }
}

/// Muscle groups drawn on the muscle map (each maps to regions of BodyMapData).
enum Muscle: String, CaseIterable {
    case neck, traps, frontDelts, rearDelts, chest, biceps, triceps, forearms, upperBack, lowerBack,
         abs, obliques, glutes, hipAbductors, adductors, quads, hamstrings, calves

    var label: String {
        switch self {
        case .neck: "Neck"
        case .traps: "Traps"
        case .frontDelts: "Front shoulders"
        case .rearDelts: "Rear shoulders"
        case .chest: "Chest"
        case .biceps: "Biceps"
        case .triceps: "Triceps"
        case .forearms: "Forearms & grip"
        case .upperBack: "Upper back & lats"
        case .lowerBack: "Lower back"
        case .abs: "Abs"
        case .obliques: "Obliques"
        case .glutes: "Glutes"
        case .hipAbductors: "Outer hips"
        case .adductors: "Inner thighs"
        case .quads: "Quads"
        case .hamstrings: "Hamstrings"
        case .calves: "Calves"
        }
    }
}

struct Exercise: Identifiable {
    let id: String
    let name: String
    let kind: ExerciseKind
    /// One sentence: what it is and why it's in the program.
    let why: String
    let setup: [String]
    let cues: [String]
    let mistakes: [String]
    let safety: [String]
    let focus: [BodyPart]
    let motion: Motion
    /// Starting weight for bell exercises, as a Yes4All dial index (7.8-40 lb); `Kettlebell.startIndex` maps it to your bells.
    var startWeight: Int = 0
    /// Rep range: new moves start at the bottom. Feedback after a session moves reps (or seconds) by `repStep`.
    var repRange: ClosedRange<Int> = 5...10
    var repStep = 1
    /// Library grouping and the role this move can fill in a session.
    var category: ExerciseCategory = .mobility
    var level: ExerciseLevel = .beginner
    /// Muscles doing most of the work (dark orange on the map) and helpers (light orange).
    var primary: [Muscle] = []
    var secondary: [Muscle] = []
    /// Program week from which the app may introduce this move (it's always visible in the library).
    var introWeek = 1
    /// Done one side at a time (sets are per side).
    var perSide = false
    /// Amount is seconds (holds, carries) rather than reps.
    var timed = false
}

enum Library {
    static let all: [Exercise] = [
        hingeDrill, deadlift, gobletSquat, row, suitcaseMarch, swing,
        chinTuck, wallAngel, thoracicRotation, catCow, upperTrapStretch, scapSqueeze,
        hipFlexorStretch, quadStretch, hamstringStretch, ankleRock, calfStretch,
    ] + lowerBodyMoves + upperBodyMoves + coreFullBodyMoves

    static func exercise(_ id: String) -> Exercise {
        guard let e = all.first(where: { $0.id == id }) else { fatalError("Unknown exercise \(id)") }
        return e
    }

    // MARK: Helpers shared by several moves

    /// Rotates a floor-frame vector about the vertical axis (degrees, + = toward the figure's left), to follow a torso twist.
    private static func yaw(_ v: P3, _ degrees: Double) -> P3 {
        let a = degrees * .pi / 180
        return P3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a))
    }

    /// Both feet on the floor `width` either side of the middle, pelvis centre at `pelvis`.
    private static func stance(_ p: inout Pose, pelvis: P3, width: Double = 0.14) {
        p.pelvisAt = pelvis
        p.footL = P3(width, 0, 0); p.footR = P3(-width, 0, 0)
    }

    /// Both hands in the crease at the front of the hips, elbows out and back. `pelvis` is the pelvis centre.
    private static func handsOnHips(_ p: inout Pose, pelvis: P3) {
        p.handL = pelvis + P3(0.21, 0.03, 0.03); p.handR = pelvis + P3(-0.21, 0.03, 0.03)
        p.elbowDirL = P3(1, 0.1, -0.6); p.elbowDirR = P3(-1, 0.1, -0.6)
    }

    /// Arms folded across the chest, each hand on the opposite shoulder (the right one in front), turned with the chest by `twist`.
    private static func crossedArms(twist: Double) -> Pose {
        Pose.standing.with {
            stance(&$0, pelvis: P3(0, 0.93, 0))
            $0.twist = twist
            $0.handL = yaw(P3(-0.15, 1.42, 0.16), twist); $0.handR = yaw(P3(0.15, 1.36, 0.21), twist)
            $0.elbowDirL = yaw(P3(0.3, -0.5, 1), twist); $0.elbowDirR = yaw(P3(-0.3, -0.5, 1), twist)
        }
    }

    /// Goblet squat: the bell upright at the chest, hands on the horns, elbows pointing down.
    private static func gobletSquat(pelvis: P3, lean: Double, grip: P3) -> Pose {
        Pose.standing.with {
            stance(&$0, pelvis: pelvis, width: 0.18)
            $0.lean = lean
            $0.grip(grip, width: 0.1); $0.bell = .both
            $0.elbowDirL = P3(0.3, -1, -0.2); $0.elbowDirR = P3(-0.3, -1, -0.2)
        }
    }

    /// Hinged over with the left hand on a desk and the right arm free to row.
    private static let rowStance = Pose.standing.with {
        stance(&$0, pelvis: P3(0, 0.88, -0.22))
        $0.lean = 55; $0.neck = -22
        $0.handL = P3(0.19, 0.76, 0.36); $0.elbowDirL = P3(1, -0.3, -0.3)
        $0.bell = .right
    }

    /// Suitcase carry: bell in the right hand at the side, optionally one foot lifted for a march.
    private static func marchStance(leftFoot: P3 = P3(0.11, 0, 0), rightFoot: P3 = P3(-0.11, 0, 0)) -> Pose {
        Pose.standing.with {
            $0.pelvisAt = P3(0, 0.93, 0)
            $0.footL = leftFoot; $0.footR = rightFoot
            $0.handR = P3(-0.27, 0.85, 0); $0.elbowDirR = P3(-1, -0.3, -0.3)
            $0.bell = .right
        }
    }

    /// Swing: wide stance, bell in both hands, handle trailing the forearms.
    private static let swingStance = Pose.standing.with {
        $0.footL = P3(0.22, 0, 0); $0.footR = P3(-0.22, 0, 0)
        $0.bell = .both; $0.hang = .alongArm
    }

    /// Wall angel: feet a little ahead of the body, back to the wall.
    private static let wallAngelStance = Pose.standing.with {
        $0.pelvisAt = P3(0, 0.93, -0.03)
        $0.footL = P3(0.12, 0, 0.08); $0.footR = P3(-0.12, 0, 0.08)
    }

    /// Standing cat-cow: hips back, knees bent, hands on the thighs just above the knees.
    private static let catCowStance = Pose.standing.with {
        $0.pelvisAt = P3(0, 0.78, -0.22)
        $0.footL = P3(0.17, 0, 0); $0.footR = P3(-0.17, 0, 0)
        $0.handL = P3(0.13, 0.63, 0.04); $0.handR = P3(-0.13, 0.63, 0.04)
        $0.elbowDirL = P3(1, 0, -0.3); $0.elbowDirR = P3(-1, 0, -0.3)
    }

    // MARK: Fundamentals

    static let hingeDrill = Exercise(
        id: "hinge_drill",
        name: "Hip hinge wall tap",
        kind: .bodyweight,
        why: "The hip hinge is the base of the deadlift and the swing. This drill teaches it without any weight.",
        setup: [
            "Stand with your back to a wall, heels about one foot-length away from it.",
            "Feet hip-width apart, knees soft (slightly bent, not locked).",
            "Hands on the front of your hips, fingers in the crease.",
        ],
        cues: [
            "Push your hips straight back until your butt taps the wall.",
            "Shins stay nearly vertical. Your chest tips forward because your hips go back, not because you bend your spine.",
            "Keep your back flat and your neck long, eyes on the floor a few feet ahead.",
            "Stand up by squeezing your glutes and driving your hips forward.",
        ],
        mistakes: [
            "Squatting: knees shoot forward and hips drop instead of going back.",
            "Rounding the lower back to reach the wall.",
            "Leaning back at the top instead of standing tall.",
        ],
        safety: [
            "Move only as far as you can keep your back flat. Step closer to the wall if you can't reach it.",
        ],
        focus: [.glutes, .hamstrings],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with { stance(&$0, pelvis: P3(0, 0.935, 0)); handsOnHips(&$0, pelvis: P3(0, 0.935, 0)) }, hold: 0.6, move: 1.3, label: "Stand tall"),
            Keyframe(pose: Pose.standing.with {
                stance(&$0, pelvis: P3(0, 0.86, -0.20)); $0.lean = 58; $0.neck = -25
                handsOnHips(&$0, pelvis: P3(0, 0.86, -0.20))
            }, hold: 0.5, move: 1.1, label: "Hips back to the wall"),
        ], props: [.wall(z: -0.33)]),
        repRange: 8...12, repStep: 2,
        category: .hinge, level: .beginner, primary: [.glutes, .hamstrings], secondary: [.lowerBack], introWeek: 1
    )

    static let deadlift = Exercise(
        id: "kb_deadlift",
        name: "Kettlebell deadlift",
        kind: .bell,
        why: "Picks the bell up off the floor with a hip hinge. It builds the glutes and back of the legs and teaches the swing's position safely.",
        setup: [
            "Feet hip- to shoulder-width apart, bell on the floor between your arches (the middle of your feet).",
            "Hinge: hips back, soft knees, flat back, then grab the handle with both hands.",
            "Shoulders slightly higher than your hips. Pull your shoulders down away from your ears and try to bend the handle (this switches on your upper back).",
        ],
        cues: [
            "Big breath into your belly and brace like someone is about to poke your stomach.",
            "Push the floor away and drive your hips forward to stand up.",
            "Stand tall at the top: glutes squeezed, knees straight, no leaning back.",
            "Lower it the same way: hips back first, bell straight down between your feet.",
        ],
        mistakes: [
            "Bell too far in front of your feet, which pulls your back round.",
            "Squatting the bell up with your knees instead of hinging.",
            "Shrugging your shoulders toward your ears (watch this with a tight neck).",
            "Leaning back at the top.",
        ],
        safety: [
            "Back pain (not muscle tiredness) means stop and lighten the bell.",
            "Always set the bell down with control. Never drop it from your hands.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.935, 0); $0.footL = P3(0.17, 0, 0); $0.footR = P3(-0.17, 0, 0)
                $0.grip(P3(0, 0.88, 0.12)); $0.bell = .both
            }, hold: 0.6, move: 0.7, label: "Stand tall, glutes tight"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.72, -0.17); $0.footL = P3(0.17, 0, 0); $0.footR = P3(-0.17, 0, 0)
                $0.lean = 52; $0.neck = -22
                $0.grip(P3(0, 0.58, 0.12)); $0.bell = .both
            }, hold: 0, move: 0.6, label: "Hinge, bell travels down"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.56, -0.3); $0.footL = P3(0.17, 0, 0); $0.footR = P3(-0.17, 0, 0)
                $0.lean = 76; $0.neck = -30
                $0.grip(P3(0, 0.27, 0.12)); $0.bell = .both
            }, hold: 0.5, move: 0.6, label: "Hips back, flat back"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.72, -0.17); $0.footL = P3(0.17, 0, 0); $0.footR = P3(-0.17, 0, 0)
                $0.lean = 52; $0.neck = -22
                $0.grip(P3(0, 0.58, 0.12)); $0.bell = .both
            }, hold: 0, move: 0.7, label: "Drive the hips forward"),
        ]),
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .hinge, level: .beginner, primary: [.glutes, .hamstrings], secondary: [.lowerBack, .upperBack, .forearms, .abs], introWeek: 1
    )

    static let gobletSquat = Exercise(
        id: "goblet_squat",
        name: "Goblet squat to a chair",
        kind: .bell,
        why: "Legs and core strength. Holding the bell at your chest keeps you upright, and the chair sets a safe depth.",
        setup: [
            "Stand in front of a chair, feet shoulder-width apart, toes turned out a little.",
            "Hold the bell upside down by the horns (the sides of the handle), close to your chest, elbows pointing down.",
        ],
        cues: [
            "Sit down between your heels until you lightly touch the chair. Don't flop onto it.",
            "Knees follow the direction of your toes.",
            "Chest up, bell glued to your chest.",
            "Push through your whole foot to stand back up and squeeze your glutes at the top.",
        ],
        mistakes: [
            "Heels lifting off the floor.",
            "Knees caving inward.",
            "Bell drifting away from your chest, which pulls you forward.",
        ],
        safety: [
            "Use the chair every time while you learn. Go only as deep as you can keep your back straight.",
        ],
        focus: [.quads, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: gobletSquat(pelvis: P3(0, 0.935, 0), lean: 0, grip: P3(0, 1.30, 0.26)), hold: 0.6, move: 1.6, label: "Stand tall"),
            Keyframe(pose: gobletSquat(pelvis: P3(0, 0.59, -0.27), lean: 25, grip: P3(0, 0.97, 0.20)), hold: 0.4, move: 1.2, label: "Sit between your heels"),
        ], props: [.chair(z: -0.42)]),
        startWeight: 2, repRange: 5...10, repStep: 1,
        category: .squat, level: .beginner, primary: [.quads, .glutes], secondary: [.adductors, .hamstrings, .abs, .upperBack], introWeek: 1
    )

    static let row = Exercise(
        id: "supported_row",
        name: "One-arm row (hand on desk)",
        kind: .bell,
        why: "Strengthens the upper back muscles that pull your shoulders back, which helps posture and a tight upper back.",
        setup: [
            "Put your free hand on your desk or a sturdy chair. Step back into a hinge with a flat back.",
            "Bell hangs straight under your working shoulder.",
        ],
        cues: [
            "Pull your elbow back toward your hip pocket, not up toward your ear.",
            "Squeeze your shoulder blade back and down at the top and pause for a second.",
            "Lower all the way until your arm is straight.",
            "Neck long, eyes on the floor. Don't crane your head up.",
        ],
        mistakes: [
            "Shrugging the shoulder toward your ear.",
            "Twisting your torso to heave the bell up.",
            "Rushing: no pause at the top.",
        ],
        safety: [
            "Make sure the desk or chair won't slide before you lean on it.",
        ],
        focus: [.upperBack, .arms],
        motion: Motion(keyframes: [
            Keyframe(pose: rowStance.with {
                $0.handR = P3(-0.19, 0.70, 0.11); $0.elbowDirR = P3(-0.3, -0.3, -1)
            }, hold: 0.4, move: 1.0, label: "Arm long"),
            Keyframe(pose: rowStance.with {
                $0.handR = P3(-0.24, 0.96, 0.02); $0.elbowDirR = P3(-0.3, 0.6, -1)
            }, hold: 0.8, move: 1.3, label: "Elbow to hip pocket"),
        ], props: [.desk(x: 0.5, z: 0.24)]),
        startWeight: 1, repRange: 6...12, repStep: 2,
        category: .pull, level: .beginner, primary: [.upperBack], secondary: [.rearDelts, .biceps, .forearms, .obliques], introWeek: 1, perSide: true
    )

    static let suitcaseMarch = Exercise(
        id: "suitcase_march",
        name: "Suitcase hold march",
        kind: .bell,
        why: "Carrying weight in one hand trains your core to keep you straight and teaches you to keep the shoulder down.",
        setup: [
            "Pick the bell up beside you like a suitcase (hinge down, don't bend sideways).",
        ],
        cues: [
            "Stand tall, don't lean away from or toward the bell.",
            "Shoulders level and down, away from your ears.",
            "March slowly in place, lifting each knee to about hip height.",
            "Breathe normally.",
        ],
        mistakes: [
            "Leaning toward the bell side.",
            "Shrugging the shoulder that holds the bell.",
            "Holding your breath.",
        ],
        safety: [
            "Clear the floor around you first.",
        ],
        focus: [.core, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: marchStance(), hold: 0.2, move: 0.5, label: "Stand tall"),
            Keyframe(pose: marchStance(leftFoot: P3(0.11, 0.42, 0.34)), hold: 0.4, move: 0.5, label: "Left knee up"),
            Keyframe(pose: marchStance(), hold: 0.2, move: 0.5, label: "Stand tall"),
            Keyframe(pose: marchStance(rightFoot: P3(-0.11, 0.42, 0.34)), hold: 0.4, move: 0.5, label: "Right knee up"),
        ]),
        startWeight: 2, repRange: 20...45, repStep: 5,
        category: .carry, level: .beginner, primary: [.obliques, .abs], secondary: [.forearms, .traps, .hipAbductors], introWeek: 1, perSide: true, timed: true
    )

    static let swing = Exercise(
        id: "two_hand_swing",
        name: "Two-hand kettlebell swing",
        kind: .bell,
        why: "The signature kettlebell move: a fast, powerful hip hinge. It builds glutes, hamstrings, grip and conditioning. Unlocks from week 3.",
        setup: [
            "Clear about 6 ft in front of and behind you.",
            "Bell on the floor about a foot in front of your toes. Hinge and grab the handle with both hands, tilting the bell toward you.",
        ],
        cues: [
            "Hike it back high between your thighs, like a football snap. Your forearms brush your inner thighs.",
            "Snap your hips forward and squeeze your glutes hard. Your arms are just ropes: the hips throw the bell.",
            "The bell floats to about chest height. Breathe out sharply at the top (a short 'tsss').",
            "Let it fall. Wait until your forearms reach your hips, then hinge back.",
            "To stop: hike it back one last time and set it down in front of you.",
        ],
        mistakes: [
            "Squatting the swing (knees forward) instead of hinging (hips back).",
            "Lifting the bell with your arms and shoulders.",
            "Leaning back at the top.",
            "Letting the bell swing low, below your knees.",
        ],
        safety: [
            "Stop the set as soon as your form gets sloppy. Never grind out messy reps.",
            "If your neck tightens, keep your gaze forward and down and your shoulders pulled away from your ears.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: swingStance.with {
                $0.pelvisAt = P3(0, 0.84, -0.27); $0.lean = 62; $0.neck = -28
                $0.grip(P3(0, 0.78, -0.22))
            }, hold: 0.05, move: 0.3, label: "Hike back"),
            Keyframe(pose: swingStance.with {
                $0.pelvisAt = P3(0, 0.90, -0.12); $0.lean = 40; $0.neck = -18
                $0.grip(P3(0, 0.95, 0.30))
            }, hold: 0, move: 0.22, label: "Snap hips"),
            Keyframe(pose: swingStance.with {
                $0.pelvisAt = P3(0, 0.93, 0.02); $0.lean = -2
                $0.grip(P3(0, 1.36, 0.56))
            }, hold: 0.15, move: 0.35, label: "Bell floats to chest height"),
            Keyframe(pose: swingStance.with {
                $0.pelvisAt = P3(0, 0.93, -0.03); $0.lean = 8
                $0.grip(P3(0, 1.0, 0.38))
            }, hold: 0, move: 0.3, label: "Let it fall"),
            Keyframe(pose: swingStance.with {
                $0.pelvisAt = P3(0, 0.90, -0.10); $0.lean = 30; $0.neck = -12
                $0.grip(P3(0, 0.85, 0.12))
            }, hold: 0, move: 0.3, label: "Forearms reach the hips"),
        ]),
        startWeight: 2, repRange: 8...15, repStep: 1,
        category: .ballistic, level: .beginner, primary: [.glutes, .hamstrings], secondary: [.lowerBack, .abs, .forearms, .upperBack, .frontDelts], introWeek: 1
    )

    // MARK: Upper back and neck mobility

    static let chinTuck = Exercise(
        id: "chin_tuck",
        name: "Chin tuck",
        kind: .mobility,
        why: "Undoes the head-forward desk posture that loads your neck.",
        setup: ["Sit or stand tall, shoulders relaxed, eyes level."],
        cues: [
            "Glide your head straight back, making a double chin. Keep your eyes level.",
            "Hold for 3 seconds, feeling a stretch at the base of your skull.",
            "Relax forward to neutral, then repeat.",
        ],
        mistakes: ["Nodding your chin down to your chest.", "Tipping your head back to look up."],
        safety: ["Gentle only. Stop if you feel pain, tingling or dizziness."],
        focus: [.neck],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with { $0.headBack = -0.02 }, hold: 0.8, move: 0.8, label: "Relaxed"),
            Keyframe(pose: Pose.standing.with { $0.headBack = 0.05 }, hold: 3.0, move: 0.8, label: "Glide back, hold"),
        ]),
        repRange: 8...12, repStep: 2,
        category: .mobility, level: .beginner, primary: [.neck], secondary: [.upperBack], introWeek: 1
    )

    static let wallAngel = Exercise(
        id: "wall_angel",
        name: "Wall angel",
        kind: .mobility,
        why: "Opens a tight upper back and chest and trains the muscles that hold your shoulders back.",
        setup: [
            "Back against a wall, feet a little forward, lower back gently toward the wall.",
            "Arms in a goal-post shape against the wall: elbows at shoulder height, bent 90°.",
        ],
        cues: [
            "Slide your arms up the wall as far as you can while keeping contact.",
            "Slide them back down, pulling your elbows toward your ribs.",
            "Slow and smooth, ribs down.",
        ],
        mistakes: ["Arching your lower back off the wall.", "Shrugging your shoulders up."],
        safety: ["Only go as high as you can without pinching in the shoulder."],
        focus: [.upperBack, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: wallAngelStance.with {
                $0.handL = P3(0.50, 1.84, -0.12); $0.handR = P3(-0.50, 1.84, -0.12)
                $0.elbowDirL = P3(1, -0.3, -0.3); $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 0.4, move: 1.6, label: "Goal post"),
            Keyframe(pose: wallAngelStance.with {
                $0.handL = P3(0.44, 2.08, -0.12); $0.handR = P3(-0.44, 2.08, -0.12)
                $0.elbowDirL = P3(1, 0.3, -0.3); $0.elbowDirR = P3(-1, 0.3, -0.3)
            }, hold: 0.4, move: 1.6, label: "Slide up"),
        ], props: [.wall(z: -0.17)]),
        repRange: 6...10, repStep: 2,
        category: .mobility, level: .beginner, primary: [.upperBack, .traps], secondary: [.rearDelts, .chest], introWeek: 1
    )

    static let thoracicRotation = Exercise(
        id: "thoracic_rotation",
        name: "Standing upper-back rotation",
        kind: .mobility,
        why: "Gets the stiff middle of your back (the thoracic spine) turning again after hours at a desk.",
        setup: ["Stand tall, feet hip-width apart, arms crossed over your chest."],
        cues: [
            "Keep your hips facing forward.",
            "Turn your chest slowly to one side and breathe out as you turn.",
            "Come back through the middle and turn to the other side.",
        ],
        mistakes: ["Turning your hips and knees with you.", "Jerking into the end of the range."],
        safety: ["Smooth and pain-free."],
        focus: [.upperBack],
        motion: Motion(keyframes: [
            Keyframe(pose: crossedArms(twist: 40), hold: 0.6, move: 0.8, label: "Turn left"),
            Keyframe(pose: crossedArms(twist: 0), hold: 0, move: 0.8, label: "Through the middle"),
            Keyframe(pose: crossedArms(twist: -40), hold: 0.6, move: 0.8, label: "Turn right"),
            Keyframe(pose: crossedArms(twist: 0), hold: 0, move: 0.8, label: "Through the middle"),
        ]),
        repRange: 6...10, repStep: 2,
        category: .mobility, level: .beginner, primary: [.upperBack, .obliques], secondary: [.abs], introWeek: 1
    )

    static let catCow = Exercise(
        id: "standing_cat_cow",
        name: "Standing cat-cow",
        kind: .mobility,
        why: "Rounds and arches the upper back to loosen it.",
        setup: ["Hips back and knees bent, hands on your thighs just above the knees, back flat."],
        cues: [
            "Cat: round your upper back, pushing between your shoulder blades toward the ceiling, and tuck your chin.",
            "Cow: lift your chest forward and open it, looking slightly ahead. Don't crank your neck back.",
            "Move slowly with your breath.",
        ],
        mistakes: ["Moving only your neck.", "Throwing your head back in the cow."],
        safety: ["Stay in a comfortable range."],
        focus: [.upperBack, .neck],
        motion: Motion(keyframes: [
            Keyframe(pose: catCowStance.with {
                $0.lean = 55; $0.curve = 26; $0.neck = 25
            }, hold: 0.6, move: 1.6, label: "Cat: round"),
            Keyframe(pose: catCowStance.with {
                $0.lean = 58; $0.curve = -14; $0.neck = -12
            }, hold: 0.6, move: 1.6, label: "Cow: open chest"),
        ]),
        repRange: 6...10, repStep: 2,
        category: .mobility, level: .beginner, primary: [.upperBack, .lowerBack], secondary: [.abs, .neck], introWeek: 1
    )

    static let upperTrapStretch = Exercise(
        id: "upper_trap_stretch",
        name: "Upper trap stretch",
        kind: .mobility,
        why: "Stretches the muscle running from your neck to your shoulder, a common spot for desk tension.",
        setup: ["Stand tall, right arm long and pressed down toward the floor."],
        cues: [
            "Tilt your left ear toward your left shoulder.",
            "Optional: rest your left hand on your head for gentle extra weight. Don't pull.",
            "Breathe slowly and hold, then switch sides.",
        ],
        mistakes: ["Pulling hard on your head.", "Letting the anchored shoulder ride up."],
        safety: ["A mild stretch only. Numbness or tingling down an arm means stop."],
        focus: [.neck, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.neckTilt = 35
                $0.handL = P3(0.07, 1.84, 0); $0.elbowDirL = P3(1, 0, 0)
                $0.handR = P3(-0.23, 0.90, 0); $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 2.5, move: 1.2, label: "Ear to left shoulder"),
            Keyframe(pose: Pose.standing.with {
                $0.handL = P3(0.23, 0.90, 0); $0.elbowDirL = P3(1, -0.3, -0.3)
                $0.handR = P3(-0.23, 0.90, 0); $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 0.5, move: 1.2, label: "Back to center"),
            Keyframe(pose: Pose.standing.with {
                $0.neckTilt = -35
                $0.handR = P3(-0.07, 1.84, 0); $0.elbowDirR = P3(-1, 0, 0)
                $0.handL = P3(0.23, 0.90, 0); $0.elbowDirL = P3(1, -0.3, -0.3)
            }, hold: 2.5, move: 1.2, label: "Ear to right shoulder"),
            Keyframe(pose: Pose.standing.with {
                $0.handL = P3(0.23, 0.90, 0); $0.elbowDirL = P3(1, -0.3, -0.3)
                $0.handR = P3(-0.23, 0.90, 0); $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 0.5, move: 1.2, label: "Back to center"),
        ]),
        repRange: 20...40, repStep: 5,
        category: .mobility, level: .beginner, primary: [.traps, .neck], introWeek: 1, perSide: true, timed: true
    )

    static let scapSqueeze = Exercise(
        id: "scap_squeeze",
        name: "Shoulder blade squeeze",
        kind: .mobility,
        why: "Wakes up the muscles between your shoulder blades that desk posture switches off.",
        setup: ["Stand or sit tall, arms straight out in front at shoulder height."],
        cues: [
            "Pull your elbows back and out, squeezing your shoulder blades together and down.",
            "Imagine tucking your shoulder blades into your back pockets.",
            "Hold 2 seconds, then reach forward again.",
        ],
        mistakes: ["Shrugging up instead of squeezing back and down.", "Arching your lower back."],
        safety: ["Easy effort."],
        focus: [.upperBack, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.handL = P3(0.17, 1.50, 0.60); $0.handR = P3(-0.17, 1.50, 0.60)
                $0.elbowDirL = P3(0.4, -1, 0); $0.elbowDirR = P3(-0.4, -1, 0)
            }, hold: 0.4, move: 1.0, label: "Reach forward"),
            Keyframe(pose: Pose.standing.with {
                $0.handL = P3(0.30, 1.35, 0.20); $0.handR = P3(-0.30, 1.35, 0.20)
                $0.elbowDirL = P3(1, -0.3, -1); $0.elbowDirR = P3(-1, -0.3, -1)
            }, hold: 1.6, move: 1.0, label: "Squeeze back and down"),
        ]),
        repRange: 10...15, repStep: 1,
        category: .mobility, level: .beginner, primary: [.upperBack, .rearDelts], secondary: [.traps], introWeek: 1
    )

    // MARK: Hips, thighs, hamstrings and ankles (for long sitting)

    /// Half-kneeling with the left foot forward and the right knee on the floor (the right shin lies along the floor behind it).
    private static func halfKneel(_ pelvis: P3) -> Pose {
        Pose.standing.with {
            $0.pelvisAt = pelvis
            $0.footL = P3(0.10, 0, 0.34)
            $0.footR = P3(-0.10, 0, -0.55)
        }
    }

    static let hipFlexorStretch = Exercise(
        id: "hip_flexor_stretch",
        name: "Half-kneeling hip flexor stretch",
        kind: .mobility,
        why: "Sitting keeps the muscles at the front of your hips and thighs short. This lengthens them and takes pull off your lower back.",
        setup: [
            "Kneel on your right knee on a cushion or folded towel, left foot flat in front, both knees bent about 90°.",
            "Tall torso, hands on your hips.",
        ],
        cues: [
            "Tuck your tailbone slightly under and squeeze your right glute hard. You may feel the stretch already.",
            "Keeping that squeeze, shift your hips forward a few inches until you feel a stretch at the front of the right hip and thigh.",
            "Stay tall: ribs down, no arching your lower back.",
            "Breathe slowly and hold, then switch legs.",
        ],
        mistakes: [
            "Arching your lower back to fake more range.",
            "Lunging far forward without the glute squeeze.",
        ],
        safety: ["Pad the kneeling knee. Gentle stretch, not pain."],
        focus: [.quads, .glutes],
        motion: Motion(keyframes: [
            Keyframe(pose: halfKneel(P3(0, 0.50, -0.12)).with { handsOnHips(&$0, pelvis: P3(0, 0.50, -0.12)) }, hold: 0.8, move: 1.4, label: "Tall, squeeze back glute"),
            Keyframe(pose: halfKneel(P3(0, 0.47, 0.02)).with { $0.lean = -4; handsOnHips(&$0, pelvis: P3(0, 0.47, 0.02)) }, hold: 2.2, move: 1.4, label: "Hips forward, hold"),
        ]),
        repRange: 30...45, repStep: 5,
        category: .mobility, level: .beginner, primary: [.quads], secondary: [.glutes, .abs], introWeek: 1, perSide: true, timed: true
    )

    static let quadStretch = Exercise(
        id: "quad_stretch",
        name: "Standing quad stretch",
        kind: .mobility,
        why: "Stretches the front of the thigh, which stays shortened while you sit.",
        setup: ["Stand beside your desk or a wall and hold it with one hand for balance."],
        cues: [
            "Bend your right knee and hold your right ankle (or sock) behind you.",
            "Knees side by side, standing knee soft.",
            "Gently squeeze your right glute to push your hip forward. Feel it along the front of the thigh.",
            "Hold, then switch legs.",
        ],
        mistakes: ["Letting the bent knee drift forward or out to the side.", "Arching your lower back."],
        safety: ["If you can't reach your ankle, loop a towel or strap around it."],
        focus: [.quads],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.93, 0); $0.footL = P3(0.11, 0, 0); $0.footR = P3(-0.11, 0, 0)
                $0.handL = P3(0.40, 1.15, 0.06); $0.elbowDirL = P3(1, -0.4, -0.2)
                $0.handR = P3(-0.24, 0.88, 0); $0.elbowDirR = P3(-1, -0.3, -0.3)
                $0.kneeDir = P3(0, -1, 0.3)
            }, hold: 0.5, move: 1.2, label: "Stand tall"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.93, 0.03); $0.footL = P3(0.11, 0, 0); $0.footR = P3(-0.11, 0.83, -0.24)
                $0.handL = P3(0.40, 1.15, 0.06); $0.elbowDirL = P3(1, -0.4, -0.2)
                $0.handR = P3(-0.11, 0.93, -0.24); $0.elbowDirR = P3(-0.4, -0.3, -1)
                $0.kneeDir = P3(0, -1, 0.3)
            }, hold: 2.5, move: 1.2, label: "Heel to glute, hold"),
        ], props: [.sideWall(x: 0.46)]),
        repRange: 30...45, repStep: 5,
        category: .mobility, level: .beginner, primary: [.quads], introWeek: 1, perSide: true, timed: true
    )

    static let hamstringStretch = Exercise(
        id: "hamstring_stretch",
        name: "Hamstring stretch (heel on a chair)",
        kind: .mobility,
        why: "Lengthens the back of the thighs, which tighten from sitting and pull on your lower back.",
        setup: [
            "Put your right heel on a low chair or step, leg nearly straight, toes up.",
            "Standing leg slightly bent, hands on your thighs.",
        ],
        cues: [
            "Hinge forward from your hips with a flat back, like a mini deadlift, until you feel the back of the thigh.",
            "Don't reach for your toes by rounding your back. Chest forward, not down.",
            "Breathe out and ease a little further each breath. Hold, then switch legs.",
        ],
        mistakes: ["Rounding your back.", "Locking the knee hard."],
        safety: ["A stretch feeling only. Tingling or pain down the leg means ease off and lower the chair."],
        focus: [.hamstrings],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.935, -0.02); $0.footL = P3(0.10, 0, 0); $0.footR = P3(-0.10, 0.45, 0.74)
                $0.handL = P3(0.19, 0.88, 0.05); $0.handR = P3(-0.19, 0.88, 0.05)
                $0.elbowDirL = P3(1, 0, -0.6); $0.elbowDirR = P3(-1, 0, -0.6)
            }, hold: 0.6, move: 1.6, label: "Heel up, tall"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.935, -0.02); $0.footL = P3(0.10, 0, 0); $0.footR = P3(-0.10, 0.45, 0.74)
                $0.lean = 50; $0.neck = -18
                $0.handL = P3(0.15, 0.84, 0.14); $0.handR = P3(-0.14, 0.86, 0.26)
                $0.elbowDirL = P3(1, 0, -0.6); $0.elbowDirR = P3(-1, 0, -0.6)
            }, hold: 2.4, move: 1.4, label: "Hinge forward, flat back"),
        ], props: [.chair(z: 0.74)]),
        repRange: 30...45, repStep: 5,
        category: .mobility, level: .beginner, primary: [.hamstrings], secondary: [.calves, .lowerBack], introWeek: 1, perSide: true, timed: true
    )

    static let ankleRock = Exercise(
        id: "ankle_rock",
        name: "Half-kneeling ankle rocks",
        kind: .mobility,
        why: "Loosens stiff ankles and calves so your knee can travel over your toes, which squats and lunges need.",
        setup: ["Half-kneel with your left foot in front, hands resting on your left knee."],
        cues: [
            "Keeping your front heel down, rock your left knee forward over your toes as far as you can.",
            "Pause a second, then rock back.",
            "Knee tracks over your second and third toes, not inward.",
            "Do all the reps, then switch legs.",
        ],
        mistakes: ["Letting the front heel lift.", "Knee caving inward."],
        safety: ["Pinching at the front of the ankle means you've gone far enough."],
        focus: [.calves],
        motion: Motion(keyframes: [
            Keyframe(pose: halfKneel(P3(0, 0.46, -0.12)).with {
                $0.lean = 22; $0.neck = -12; $0.grip(P3(0.10, 0.58, 0.28))
                $0.elbowDirL = P3(0.5, -0.3, -0.5); $0.elbowDirR = P3(-0.5, -0.3, -0.5)
            }, hold: 0.4, move: 0.9, label: "Rock back"),
            Keyframe(pose: halfKneel(P3(0, 0.46, 0.10)).with {
                $0.lean = 26; $0.neck = -14; $0.grip(P3(0.10, 0.58, 0.46))
                $0.elbowDirL = P3(0.5, -0.3, -0.5); $0.elbowDirR = P3(-0.5, -0.3, -0.5)
            }, hold: 0.8, move: 0.9, label: "Knee over toes, heel down"),
        ]),
        repRange: 10...15, repStep: 1,
        category: .mobility, level: .beginner, primary: [.calves], introWeek: 1, perSide: true
    )

    static let calfStretch = Exercise(
        id: "calf_stretch",
        name: "Wall calf stretch",
        kind: .mobility,
        why: "Stretches calves and the back of the ankle, which stiffen when your feet sit still under a desk.",
        setup: ["Face a wall, hands on it at shoulder height. Step your right foot back."],
        cues: [
            "Back leg straight, back heel pressed into the floor, toes pointing straight ahead.",
            "Bend your front knee and lean toward the wall until you feel the back calf.",
            "Hold, then bend the back knee slightly for a deeper, lower calf stretch.",
            "Switch legs.",
        ],
        mistakes: ["Back heel lifting.", "Back foot turned out."],
        safety: ["Gentle, steady stretch. No bouncing."],
        focus: [.calves],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.81, -0.10); $0.footL = P3(0.10, 0, 0.28); $0.footR = P3(-0.10, 0, -0.55)
                $0.lean = 22; $0.neck = -10
                $0.handL = P3(0.19, 1.25, 0.70); $0.handR = P3(-0.19, 1.25, 0.70)
                $0.elbowDirL = P3(0.5, -1, -0.2); $0.elbowDirR = P3(-0.5, -1, -0.2)
            }, hold: 0.4, move: 1.3, label: "Hands on the wall"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.72, 0.03); $0.footL = P3(0.10, 0, 0.28); $0.footR = P3(-0.10, 0, -0.55)
                $0.lean = 36; $0.neck = -20
                $0.handL = P3(0.19, 1.25, 0.70); $0.handR = P3(-0.19, 1.25, 0.70)
                $0.elbowDirL = P3(0.5, -1, -0.2); $0.elbowDirR = P3(-0.5, -1, -0.2)
            }, hold: 2.5, move: 1.3, label: "Back heel down, lean in"),
        ], props: [.wall(z: 0.75)]),
        repRange: 30...45, repStep: 5,
        category: .mobility, level: .beginner, primary: [.calves], introWeek: 1, perSide: true, timed: true
    )
}
