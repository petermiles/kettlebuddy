import Foundation

/// Pressing and pulling moves for the shoulders, chest, upper back and arms.
extension Library {
    static let upperBodyMoves: [Exercise] = [
        floorPress, halfKneelingPress, strictPress, pushPress, bottomsUpPress, overheadTricepsExtension,
        twoHandRow, singleArmRow, kbCurl, kbPullover, uprightRow,
    ]

    /// Exercise id -> YouTube video id.
    static let upperBodyVideos: [String: String] = [
        "floor_press": "4ULa6AJcjr8",                  // The Kettlebell Floor Press, Zack Henderson (1:36)
        "half_kneeling_press": "-YRtKyJ0t90",          // How to Do the Half Kneeling Press | Dan John Teaches, Dan John (1:46)
        "strict_press": "Ay9W-movDuE",                 // Kettlebell Exercise: Strict Press, Onnit (0:30)
        "push_press": "JYk7okndWFQ",                   // Kettlebell Single Arm Push Press, Pat Damiano (0:49)
        "bottoms_up_press": "x0gWtyBRrWk",             // Bottom Up Press - Build Shoulder Stability FAST!, Tom Morrison (1:30)
        "overhead_triceps_extension": "rts91MVCgak",   // How to: Kettlebell Tricep Extension, Bij & Gab - Kettlebell Athletes (0:25)
        "two_hand_row": "vjM-TVScoao",                 // How To Do A TWO HAND SINGLE KETTLEBELL BENT OVER ROW, Live Lean TV (0:51)
        "single_arm_row": "Im27U7BKrII",               // Single Arm Bent Over Row, Bij & Gab - Kettlebell Athletes (0:32)
        "kb_curl": "szxxVml8jHg",                      // Kettlebell two hand bicep curl exercise tutorial, Coach Becks (0:43)
        "kb_pullover": "H2XP9rtvHBQ",                  // Hooklying Kettlebell Pullover, Keep It Moving Physical Therapy & Wellness (0:57)
        "upright_row": "eYcJjTt4-d0",                  // How To: Kettlebell Upright Row, Fitness Lab (0:53)
    ]

    // MARK: Poses shared by the upper-body moves (floor frame, metres; see Pose.swift)

    /// Standing on both feet, pelvis `y` above the floor, shoulders 0.59 higher.
    private static func ubStand(_ p: inout Pose, y: Double = 0.92, z: Double = 0, legOut: Double = 6) {
        p.legOut = legOut
        p.pelvisAt = P3(0, y, z)
    }

    /// Right hand at the collarbone ("rack"), elbow tucked down in front of the ribs; `sh` = shoulder height.
    private static func ubRack(_ p: inout Pose, sh: Double) {
        p.handR = P3(-0.10, sh - 0.06, 0.13)
        p.elbowDirR = P3(0, -1, 0.4)
        p.bell = .right; p.hang = .rack
    }

    /// Right hand part-way up, passing in front of the face.
    private static func ubPressMid(_ p: inout Pose, sh: Double) {
        p.handR = P3(-0.13, sh + 0.30, 0.17)
        p.elbowDirR = P3(0, -1, 0.4)
        p.bell = .right; p.hang = .rack
    }

    /// Right arm locked out straight overhead, biceps by the ear.
    private static func ubLockout(_ p: inout Pose, sh: Double) {
        p.handR = P3(-0.15, sh + 0.62, 0.0)
        p.elbowDirR = P3(0, -1, -0.2)
        p.bell = .right; p.hang = .rack
    }

    /// Left (free) hand relaxed at the side, `sh` = shoulder height.
    private static func ubFreeAtSide(_ p: inout Pose, sh: Double) {
        p.handL = P3(0.25, sh - 0.61, 0.0)
        p.elbowDirL = P3(0.3, -1, -0.3)
    }

    /// Lying on your back, knees bent and feet flat. Pelvis on the floor, shoulders 0.59 behind it (toward -z).
    private static let ubLying = Pose.standing.with {
        $0.bodyPitch = -90
        $0.pelvisAt = P3(0, 0.15, 0)
        $0.footL = P3(0.15, 0, 0.48); $0.footR = P3(-0.15, 0, 0.48)
        $0.kneeDir = P3(0, 1, 0.2)
    }

    /// Hinged forward with a flat back, as in the deadlift. Shoulders end up about (±0.19, 1.22, 0.09).
    private static let ubHinge = Pose.standing.with {
        $0.legOut = 8
        $0.pelvisAt = P3(0, 0.85, -0.30)
        $0.lean = 70; $0.neck = -40
    }


    // MARK: Push

    static let floorPress = Exercise(
        id: "floor_press",
        name: "One-arm floor press",
        kind: .bell,
        why: "A chest, shoulder and triceps press that is safe to learn: the floor stops your elbow so your shoulder can't be overstretched.",
        setup: [
            "Lie on your back with both knees bent and feet flat on the floor.",
            "Get the bell into one hand, resting against the back of your forearm, and hold it straight up over your shoulder. Free arm rests on the floor.",
        ],
        cues: [
            "Wrist straight, knuckles pointing at the ceiling, forearm vertical.",
            "Lower slowly until the back of your upper arm touches the floor. Elbow about 45° from your body, not flared straight out.",
            "Pause for a second so you don't bounce off the floor.",
            "Press the bell straight up until your arm is straight and your shoulder blade stays flat on the floor.",
        ],
        mistakes: [
            "Letting the wrist bend back so the bell tips toward your face.",
            "Elbow flared out at 90° to your body.",
            "Bouncing your arm off the floor instead of pausing.",
        ],
        safety: [
            "Lower the bell by tipping it gently to the floor at your side when you finish. Never drop it from overhead.",
        ],
        focus: [.arms, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: ubLying.with {
                $0.handR = P3(-0.19, 0.74, -0.58); $0.elbowDirR = P3(-0.4, -1, 0)
                $0.handL = P3(0.38, 0.06, 0.02); $0.elbowDirL = P3(0.5, -1, 0)
                $0.bell = .right; $0.hang = .rack
            }, hold: 0.6, move: 1.4, label: "Arm straight up"),
            Keyframe(pose: ubLying.with {
                $0.handR = P3(-0.40, 0.40, -0.37); $0.elbowDirR = P3(-0.4, -1, 0)
                $0.handL = P3(0.38, 0.06, 0.02); $0.elbowDirL = P3(0.5, -1, 0)
                $0.bell = .right; $0.hang = .rack
            }, hold: 0.8, move: 1.4, label: "Lower until your arm touches the floor"),
        ]),
        startWeight: 1, repRange: 6...10, repStep: 1,
        category: .push, level: .beginner,
        primary: [.chest, .triceps], secondary: [.frontDelts, .abs],
        introWeek: 2, perSide: true
    )

    static let halfKneelingPress = Exercise(
        id: "half_kneeling_press",
        name: "Half-kneeling press",
        kind: .bell,
        why: "An overhead press from one knee. The kneeling position locks your hips in place, so your shoulders and core learn to press without leaning back.",
        setup: [
            "Kneel on one knee on a cushion or folded towel, other foot flat in front, both knees bent about 90°.",
            "Hold the bell in the hand on the same side as the kneeling knee, resting on your shoulder at the rack, elbow tucked against your ribs. Free hand on your hip.",
            "Squeeze the glute of your kneeling leg and stand tall.",
        ],
        cues: [
            "Brace your belly and keep your ribs down, like you're wearing a tight belt.",
            "Press the bell up and slightly in front of you. Think of pushing your biceps past your ear.",
            "Finish with your arm straight and next to your ear, with the bell resting on the back of your forearm.",
            "Lower it back to your shoulder slowly, keeping your torso tall the whole time.",
        ],
        mistakes: [
            "Leaning back and arching the lower back to get the bell up.",
            "Shrugging your shoulder up to your ear.",
            "Letting the bell crash into your shoulder at the bottom.",
        ],
        safety: [
            "Pad the kneeling knee. If your neck or shoulder pinches on the way up, press only partway and lower the bell.",
            "Do all the reps on one side, then switch.",
        ],
        focus: [.shoulders, .arms, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.50, 0)
                $0.footL = P3(0.10, 0, 0.44); $0.footR = P3(-0.10, 0, -0.44)
                $0.handL = P3(0.21, 0.54, 0.0); $0.elbowDirL = P3(1, 0, -0.4)
                ubRack(&$0, sh: 1.09)
            }, hold: 0.6, move: 1.0, label: "Bell on your shoulder, tall"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.50, 0)
                $0.footL = P3(0.10, 0, 0.44); $0.footR = P3(-0.10, 0, -0.44)
                $0.handL = P3(0.21, 0.54, 0.0); $0.elbowDirL = P3(1, 0, -0.4)
                ubPressMid(&$0, sh: 1.09)
            }, hold: 0.0, move: 0.9, label: "Press up, arm by your ear"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.50, 0)
                $0.footL = P3(0.10, 0, 0.44); $0.footR = P3(-0.10, 0, -0.44)
                $0.handL = P3(0.21, 0.54, 0.0); $0.elbowDirL = P3(1, 0, -0.4)
                ubLockout(&$0, sh: 1.09)
            }, hold: 0.8, move: 0.9, label: "Press up, arm by your ear"),
            Keyframe(pose: Pose.standing.with {
                $0.pelvisAt = P3(0, 0.50, 0)
                $0.footL = P3(0.10, 0, 0.44); $0.footR = P3(-0.10, 0, -0.44)
                $0.handL = P3(0.21, 0.54, 0.0); $0.elbowDirL = P3(1, 0, -0.4)
                ubPressMid(&$0, sh: 1.09)
            }, hold: 0.0, move: 1.0, label: "Bell on your shoulder, tall"),
        ]),
        startWeight: 1, repRange: 5...8, repStep: 1,
        category: .push, level: .beginner,
        primary: [.frontDelts, .triceps], secondary: [.abs, .obliques, .glutes, .traps],
        introWeek: 4, perSide: true
    )

    static let strictPress = Exercise(
        id: "strict_press",
        name: "Standing strict press",
        kind: .bell,
        why: "The classic one-arm overhead press, powered by your shoulder and arm alone. It builds shoulder strength and teaches a solid, braced standing position.",
        setup: [
            "Stand with feet about shoulder-width apart. Bell on your shoulder at the rack, elbow tucked into your ribs, wrist straight.",
            "Free hand relaxed at your side or in a fist. Squeeze your glutes and brace your belly.",
        ],
        cues: [
            "Squeeze the handle hard and press the bell straight up, keeping your forearm vertical.",
            "Your arm finishes straight, biceps near your ear, with your ribs still down.",
            "Hold the top for a moment: shoulders away from your ears, not shrugged up.",
            "Lower it back to the rack along the same path and reset before the next rep.",
        ],
        mistakes: [
            "Leaning back and arching your lower back as the bell goes up.",
            "Pressing the bell forward in an arc instead of straight up.",
            "Bending your knees to get it going. That's a different move (the push press).",
            "Letting your wrist bend back so the handle falls into your palm.",
        ],
        safety: [
            "Stop if your shoulder pinches at the top. Drop to a lighter bell or use the half-kneeling or floor press instead.",
        ],
        focus: [.shoulders, .arms, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubRack(&$0, sh: 1.51)
            }, hold: 0.6, move: 1.0, label: "Rack: bell on your shoulder"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubPressMid(&$0, sh: 1.51)
            }, hold: 0.0, move: 0.9, label: "Press straight up"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubLockout(&$0, sh: 1.51)
            }, hold: 0.8, move: 0.9, label: "Press straight up"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubPressMid(&$0, sh: 1.51)
            }, hold: 0.0, move: 1.0, label: "Rack: bell on your shoulder"),
        ]),
        startWeight: 1, repRange: 5...8, repStep: 1,
        category: .push, level: .intermediate,
        primary: [.frontDelts, .triceps], secondary: [.traps, .upperBack, .abs, .glutes],
        introWeek: 5, perSide: true
    )

    static let pushPress = Exercise(
        id: "push_press",
        name: "Push press",
        kind: .bell,
        why: "An overhead press that gets a small boost from your legs. You can lift more than a strict press, which trains the shoulders harder and teaches a full-body push.",
        setup: [
            "Stand tall, feet shoulder-width apart, bell at the rack on your shoulder with your elbow tucked in.",
            "Brace your belly and squeeze the handle.",
        ],
        cues: [
            "Dip: bend your knees a few inches with your torso upright, like you're sitting a short way down.",
            "Drive: push the floor away and straighten your legs fast.",
            "As your legs finish, let that speed carry the bell up and punch your hand to the ceiling.",
            "Finish tall with your arm straight by your ear, then lower the bell to the rack with control.",
        ],
        mistakes: [
            "A deep squat dip instead of a short one.",
            "Pressing before the legs finish pushing, so the legs add nothing.",
            "Leaning back at the top.",
        ],
        safety: [
            "Move up to a heavier bell only after you can press the lighter one smoothly for every rep.",
            "Keep your head still and your gaze forward so the bell doesn't hit your face on the way down.",
        ],
        focus: [.shoulders, .arms, .quads],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92, z: 0)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubRack(&$0, sh: 1.51)
            }, hold: 0.5, move: 0.9, label: "Rack, stand tall"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.80, z: -0.05)
                ubFreeAtSide(&$0, sh: 0.80 + 0.59)
                ubRack(&$0, sh: 1.39)
            }, hold: 0.2, move: 0.5, label: "Short dip, torso upright"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92, z: 0)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubPressMid(&$0, sh: 1.51)
            }, hold: 0.0, move: 0.35, label: "Drive up, punch it overhead"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92, z: 0)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubLockout(&$0, sh: 1.51)
            }, hold: 0.8, move: 0.5, label: "Drive up, punch it overhead"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, y: 0.92, z: 0)
                ubFreeAtSide(&$0, sh: 0.92 + 0.59)
                ubPressMid(&$0, sh: 1.51)
            }, hold: 0.0, move: 0.9, label: "Rack, stand tall"),
        ]),
        startWeight: 1, repRange: 5...8, repStep: 1,
        category: .push, level: .intermediate,
        primary: [.frontDelts, .triceps, .quads], secondary: [.glutes, .traps, .calves, .abs],
        introWeek: 7, perSide: true
    )

    static let bottomsUpPress = Exercise(
        id: "bottoms_up_press",
        name: "Bottoms-up press",
        kind: .bell,
        why: "Pressing the bell upside down is a test of control. It strengthens your grip and teaches the muscles around your shoulder to keep it steady.",
        setup: [
            "Hold the bell by the handle with the ball pointing up at the ceiling, right at your shoulder, elbow tucked in.",
            "Grip hard and keep your wrist straight and stacked over your forearm. Use a very light bell to start.",
        ],
        cues: [
            "Squeeze the handle as hard as you can to keep the bell balanced.",
            "Press straight up slowly. If the bell starts to tip, slow down and squeeze harder.",
            "At the top your arm is straight, the bell steady and pointing at the ceiling.",
            "Lower it back to your shoulder with the same slow control.",
        ],
        mistakes: [
            "A loose grip, so the bell tips and swings.",
            "Letting your wrist bend back, which makes the bell wobble.",
            "Using a bell that's too heavy to control.",
        ],
        safety: [
            "Use the lightest dial setting at first and keep the area around your head clear.",
            "If the bell tips, step away and let it fall to the floor. Never try to catch it.",
        ],
        focus: [.shoulders, .arms, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0)
                ubFreeAtSide(&$0, sh: 1.51)
                $0.handR = P3(-0.13, 1.55, 0.12); $0.elbowDirR = P3(0, -1, 0.4)
                $0.bell = .right; $0.hang = .bottomsUp
            }, hold: 0.7, move: 1.8, label: "Bell upside down at your shoulder"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0)
                ubFreeAtSide(&$0, sh: 1.51)
                $0.handR = P3(-0.15, 2.13, 0.0); $0.elbowDirR = P3(0, -1, -0.2)
                $0.bell = .right; $0.hang = .bottomsUp
            }, hold: 1.0, move: 1.8, label: "Press up slowly, bell steady"),
        ]),
        startWeight: 0, repRange: 3...6, repStep: 1,
        category: .push, level: .advanced,
        primary: [.frontDelts, .triceps, .forearms], secondary: [.upperBack, .traps, .abs, .obliques],
        introWeek: 10, perSide: true
    )

    static let overheadTricepsExtension = Exercise(
        id: "overhead_triceps_extension",
        name: "Overhead triceps extension",
        kind: .bell,
        why: "Isolates the triceps at the back of the arm, which helps all your pressing moves and balances the biceps.",
        setup: [
            "Stand with feet shoulder-width apart. Hold the bell upside down by its horns (the sides of the handle) with both hands.",
            "Raise the bell straight overhead, arms straight and close to your ears.",
        ],
        cues: [
            "Keep your upper arms pointing at the ceiling and your elbows close together.",
            "Bend only your elbows to lower the bell slowly behind your head.",
            "Straighten your elbows to push the bell back up. Squeeze the back of your arms at the top.",
            "Brace your belly and keep your ribs down so your lower back doesn't arch.",
        ],
        mistakes: [
            "Elbows flaring wide out to the sides.",
            "Arching your lower back as the bell goes up.",
            "Lowering the bell too fast, so it comes close to your head.",
        ],
        safety: [
            "Start light and keep the bell clear of your head. If your shoulders feel tight overhead, do this move lying down instead.",
        ],
        focus: [.arms, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 2.12, 0.0)); $0.bell = .both
                $0.elbowDirL = P3(0.3, 1, 0); $0.elbowDirR = P3(-0.3, 1, 0)
            }, hold: 0.6, move: 1.0, label: "Bell overhead, arms straight"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 1.95, -0.25)); $0.bell = .both
                $0.elbowDirL = P3(0.3, 1, 0); $0.elbowDirR = P3(-0.3, 1, 0)
            }, hold: 0.0, move: 0.6, label: "Elbows bend, bell behind your head"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 1.62, -0.2)); $0.bell = .both
                $0.elbowDirL = P3(0.3, 1, 0); $0.elbowDirR = P3(-0.3, 1, 0)
            }, hold: 0.7, move: 0.6, label: "Elbows bend, bell behind your head"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 1.95, -0.25)); $0.bell = .both
                $0.elbowDirL = P3(0.3, 1, 0); $0.elbowDirR = P3(-0.3, 1, 0)
            }, hold: 0.0, move: 1.0, label: "Bell overhead, arms straight"),
        ]),
        startWeight: 1, repRange: 8...12, repStep: 2,
        category: .push, level: .beginner,
        primary: [.triceps], secondary: [.frontDelts, .abs],
        introWeek: 3
    )

    // MARK: Pull

    static let twoHandRow = Exercise(
        id: "two_hand_row",
        name: "Two-hand bent-over row",
        kind: .bell,
        why: "Strengthens the muscles of your upper back and the backs of your shoulders, the ones that fight the hunched desk posture.",
        setup: [
            "Stand with feet shoulder-width apart and hinge forward with a flat back, like the deadlift, bell hanging below you.",
            "Hold the bell with both hands on the horns (the sides of the handle). Soft knees, neck long, eyes on the floor a few feet ahead.",
        ],
        cues: [
            "Start by pulling your shoulder blades together.",
            "Then pull your elbows back toward your hips, bringing the bell toward your lower ribs.",
            "Squeeze your shoulder blades back and down at the top and pause for a second.",
            "Lower slowly until your arms are straight. Your torso stays still the whole time.",
        ],
        mistakes: [
            "Standing up as you pull, which turns the row into a deadlift.",
            "Rounding your lower back.",
            "Shrugging your shoulders toward your ears.",
        ],
        safety: [
            "If your lower back aches (not just tires), stop and lighten the bell or use the one-arm row with your hand on a desk instead.",
        ],
        focus: [.upperBack, .arms],
        motion: Motion(keyframes: [
            Keyframe(pose: ubHinge.with {
                $0.grip(P3(0, 0.62, 0.12)); $0.bell = .both
                $0.elbowDirL = P3(0.3, -1, -0.3); $0.elbowDirR = P3(-0.3, -1, -0.3)
            }, hold: 0.5, move: 1.2, label: "Arms long, flat back"),
            Keyframe(pose: ubHinge.with {
                $0.grip(P3(0, 0.92, 0.07)); $0.bell = .both
                $0.elbowDirL = P3(0.3, 0.4, -1); $0.elbowDirR = P3(-0.3, 0.4, -1)
            }, hold: 0.8, move: 1.3, label: "Elbows back, squeeze shoulder blades"),
        ]),
        startWeight: 2, repRange: 8...12, repStep: 2,
        category: .pull, level: .beginner,
        primary: [.upperBack, .rearDelts], secondary: [.biceps, .forearms, .lowerBack, .traps],
        introWeek: 2
    )

    static let singleArmRow = Exercise(
        id: "single_arm_row",
        name: "One-arm row (no support)",
        kind: .bell,
        why: "A row with nothing to lean on. Your back and core have to hold you in the hinge while one arm pulls, which builds a stronger back and trunk together.",
        setup: [
            "Hinge forward with a flat back, knees soft, feet shoulder-width apart. Rest your free hand on your thigh.",
            "Bell hangs straight under your working shoulder.",
        ],
        cues: [
            "Pull your shoulder blade back first, then drive your elbow toward your hip pocket.",
            "Squeeze at the top for a second. Your torso stays level and doesn't twist.",
            "Lower the bell until your arm is straight and let the shoulder blade glide forward.",
            "Neck long, eyes on the floor.",
        ],
        mistakes: [
            "Twisting your torso to heave the bell up.",
            "Standing up as you row.",
            "Pulling your elbow up toward your ear instead of back.",
        ],
        safety: [
            "Back pain (not tiredness) means stop. Go back to the version with your hand on a desk for support.",
        ],
        focus: [.upperBack, .arms, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: ubHinge.with {
                $0.handL = P3(0.12, 0.72, -0.12); $0.elbowDirL = P3(1, 0, -0.3)
                $0.handR = P3(-0.19, 0.60, 0.09); $0.elbowDirR = P3(-0.3, -1, -0.3)
                $0.bell = .right
            }, hold: 0.4, move: 1.0, label: "Arm long, torso level"),
            Keyframe(pose: ubHinge.with {
                $0.handL = P3(0.12, 0.72, -0.12); $0.elbowDirL = P3(1, 0, -0.3)
                $0.handR = P3(-0.13, 0.93, 0.05); $0.elbowDirR = P3(-0.3, 0.4, -1)
                $0.bell = .right
            }, hold: 0.8, move: 1.3, label: "Elbow to hip pocket"),
        ]),
        startWeight: 1, repRange: 6...12, repStep: 2,
        category: .pull, level: .intermediate,
        primary: [.upperBack, .rearDelts], secondary: [.biceps, .forearms, .obliques, .lowerBack, .glutes],
        introWeek: 5, perSide: true
    )

    static let kbCurl = Exercise(
        id: "kb_curl",
        name: "Two-hand kettlebell curl",
        kind: .bell,
        why: "Builds the biceps at the front of your arm and your grip. Holding the bell with both hands keeps it steady while you learn.",
        setup: [
            "Stand with feet hip-width apart, holding the bell upside down by its horns (the sides of the handle) with both hands.",
            "Let it hang in front of your thighs with your arms straight, elbows by your ribs.",
        ],
        cues: [
            "Pin your elbows to your sides and curl the bell up toward your chest.",
            "Squeeze at the top. Shoulders stay down, away from your ears.",
            "Lower slowly for about 3 seconds until your arms are fully straight.",
            "Stand tall the whole time. No swinging.",
        ],
        mistakes: [
            "Swinging your hips or leaning back to get it up.",
            "Letting your elbows drift forward.",
            "Dropping the bell fast on the way down.",
        ],
        safety: [
            "Pick a weight you can lift for every rep without rocking your body.",
        ],
        focus: [.arms],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 0.90, 0.10)); $0.bell = .both
                $0.elbowDirL = P3(0.3, -1, -0.3); $0.elbowDirR = P3(-0.3, -1, -0.3)
            }, hold: 0.5, move: 1.4, label: "Arms straight, elbows by your ribs"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 1.38, 0.22)); $0.bell = .both
                $0.elbowDirL = P3(0.3, -1, -0.2); $0.elbowDirR = P3(-0.3, -1, -0.2)
            }, hold: 0.7, move: 1.4, label: "Curl to your chest, squeeze"),
        ]),
        startWeight: 1, repRange: 8...12, repStep: 2,
        category: .pull, level: .beginner,
        primary: [.biceps], secondary: [.forearms, .frontDelts],
        introWeek: 3
    )

    static let kbPullover = Exercise(
        id: "kb_pullover",
        name: "Lying kettlebell pullover",
        kind: .bell,
        why: "Gently opens your chest and the muscles under your armpits while strengthening them. It works against the rounded shoulders that desk work builds.",
        setup: [
            "Lie on your back with your knees bent and feet flat. Hold the bell upside down by its horns with both hands.",
            "Start with your arms straight above your chest, belly braced and lower back resting on the floor.",
        ],
        cues: [
            "Keep a soft bend in your elbows and lower the bell back past your head in a slow arc.",
            "Stop when your arms are about as far back as you can go with your ribs still down and your lower back flat.",
            "Squeeze your armpits and pull the bell back over your chest.",
            "Breathe in on the way back, out on the way up.",
        ],
        mistakes: [
            "Arching your lower back to go further.",
            "Bending your elbows so much it becomes a triceps extension.",
            "Letting the bell swing down toward your face.",
        ],
        safety: [
            "Use a light bell and keep it well clear of your head. If your shoulders pinch, stop the arc earlier.",
        ],
        focus: [.upperBack, .arms, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: ubLying.with {
                $0.grip(P3(0, 0.78, -0.58), width: 0.14); $0.bell = .both
                $0.elbowDirL = P3(1, 0.5, 0); $0.elbowDirR = P3(-1, 0.5, 0)
            }, hold: 0.6, move: 0.8, label: "Bell over your chest"),
            Keyframe(pose: ubLying.with {
                $0.grip(P3(0, 0.68, -0.88), width: 0.14); $0.bell = .both
                $0.elbowDirL = P3(1, 0.5, 0); $0.elbowDirR = P3(-1, 0.5, 0)
            }, hold: 0.0, move: 0.9, label: "Arc back, ribs down"),
            Keyframe(pose: ubLying.with {
                $0.grip(P3(0, 0.32, -1.15), width: 0.14); $0.bell = .both
                $0.elbowDirL = P3(1, 0.5, 0); $0.elbowDirR = P3(-1, 0.5, 0)
            }, hold: 0.8, move: 0.9, label: "Arc back, ribs down"),
            Keyframe(pose: ubLying.with {
                $0.grip(P3(0, 0.68, -0.88), width: 0.14); $0.bell = .both
                $0.elbowDirL = P3(1, 0.5, 0); $0.elbowDirR = P3(-1, 0.5, 0)
            }, hold: 0.0, move: 0.8, label: "Bell over your chest"),
        ]),
        startWeight: 1, repRange: 6...10, repStep: 1,
        category: .pull, level: .beginner,
        primary: [.upperBack, .chest], secondary: [.triceps, .abs],
        introWeek: 4
    )

    static let uprightRow = Exercise(
        id: "upright_row",
        name: "Upright row",
        kind: .bell,
        why: "Works the muscles on top of your shoulders and between your neck and shoulders. Done short and controlled, it builds shoulder strength for lifting and carrying.",
        setup: [
            "Stand with feet hip-width apart, holding the bell by the horns with both hands, arms straight in front of your thighs.",
            "Shoulders down and back, chest up.",
        ],
        cues: [
            "Lead with your elbows and pull the bell up along your belly and chest, keeping it close to your body.",
            "Stop when your elbows reach about shoulder height, no higher.",
            "Pause, then lower the bell slowly until your arms are straight.",
            "Keep your neck long. Don't hike your shoulders up to your ears.",
        ],
        mistakes: [
            "Shrugging your shoulders to your ears to get the bell up.",
            "Pulling the elbows above your shoulders.",
            "Swinging your body or leaning back to help.",
        ],
        safety: [
            "Pinching at the top of your shoulder or pain in your neck means stop. Raise the bell only to your lower chest, or skip this one and do rows instead.",
        ],
        focus: [.shoulders, .neck, .arms],
        motion: Motion(keyframes: [
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 0.90, 0.10), width: 0.14); $0.bell = .both
                $0.elbowDirL = P3(0.5, -1, -0.2); $0.elbowDirR = P3(-0.5, -1, -0.2)
            }, hold: 0.5, move: 1.3, label: "Arms straight, shoulders down"),
            Keyframe(pose: Pose.standing.with {
                ubStand(&$0, legOut: 8)
                $0.grip(P3(0, 1.25, 0.17), width: 0.14); $0.bell = .both
                $0.elbowDirL = P3(1, 0.2, 0); $0.elbowDirR = P3(-1, 0.2, 0)
            }, hold: 0.8, move: 1.3, label: "Elbows lead, to lower chest"),
        ]),
        startWeight: 1, repRange: 6...10, repStep: 1,
        category: .pull, level: .intermediate,
        primary: [.traps, .frontDelts], secondary: [.biceps, .upperBack, .forearms],
        introWeek: 6
    )
}
