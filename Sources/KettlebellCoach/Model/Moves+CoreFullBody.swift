import Foundation

/// Carries, core work and full-body moves.
extension Library {
    static let coreFullBodyMoves: [Exercise] = [
        farmerCarry, frontRackCarry, overheadCarry,
        halo, aroundTheBody, figureEight, russianTwist, plankPullThrough, deadBugBell,
        turkishGetUp, windmill, gobletThruster,
    ]

    /// Exercise id to YouTube video id.
    static let coreFullBodyVideos: [String: String] = [
        "farmer_carry": "-3pIEzXgpZo",       // Kettlebell Single arm farmer carry, The Strength Revolution (1:46)
        "front_rack_carry": "UnMHQsKwPCQ",   // Single Arm Kettlebell Front Rack Carry - demo, CrossFit Linchpin (1:41)
        "overhead_carry": "aVJJdia-tls",     // Waiter walk, Dan John (0:47)
        "kb_halo": "jRwUtI5aIhE",            // Kettlebell Halo, StrongFirst (1:55)
        "around_the_body": "ha-wpE4csoc",    // Kettlebell exercises- Around the body pass, Human Kinetics (0:21)
        "figure_8": "xpHWMC2_e3c",           // Classic Kettlebell - Figure 8, Iron Edge (0:32)
        "russian_twist": "PkGPokybYaU",      // How To Do A Kettlebell Russian Twist, Live Lean TV (0:31)
        "plank_pull_through": "wTinzKzL5Ls", // Core Stability- Kettlebell Plank Pull Through, Bij & Gab - Kettlebell Athletes (0:42)
        "dead_bug_bell": "556ibwFFFAM",      // Kettlebell Overhead Dead Bug, Mike Boyle Strength & Conditioning (0:41)
        "turkish_get_up": "YX6-DfhIx1o",     // How to do a Turkish Get Up, Bij & Gab - Kettlebell Athletes (1:53)
        "windmill": "Vl7yY1isVGk",           // How to perform the kettlebell windmill, Human Kinetics (0:58)
        "goblet_thruster": "AJ2sM_0j_7Q",    // Goblet Squat to Overhead Press, 24 Hour Fitness (0:45)
    ]

    // MARK: Helpers for these moves

    /// One arm as (armFwd, armOut, armTwist, elbow).
    private typealias CFArm = (Double, Double, Double, Double)

    private static func cfArms(_ p: inout Pose, left l: CFArm, right r: CFArm) {
        p.armFwdL = l.0; p.armOutL = l.1; p.armTwistL = l.2; p.elbowL = l.3
        p.armFwdR = r.0; p.armOutR = r.1; p.armTwistR = r.2; p.elbowR = r.3
    }

    /// A slow walk in place: tall, step with the left foot, step with the right. `hold` sets how the bell (and free arm) are carried.
    private static func cfCarryMotion(tall: String, swingFreeArm: Bool, hold: (inout Pose) -> Void) -> Motion {
        let stand = Pose.standing.with {
            hold(&$0)
            $0.legOut = 8
        }
        let stepLeft = stand.with {
            $0.hipL = 24; $0.kneeL = 6; $0.hipR = -16; $0.kneeR = 12
            if swingFreeArm { $0.armFwdL = -16 }
        }
        let stepRight = stand.with {
            $0.hipR = 24; $0.kneeR = 6; $0.hipL = -16; $0.kneeL = 12
            if swingFreeArm { $0.armFwdL = 16 }
        }
        return Motion(keyframes: [
            Keyframe(pose: stand, hold: 0.5, move: 0.7, label: tall),
            Keyframe(pose: stepLeft, hold: 0.1, move: 0.7, label: "Small step with the left foot"),
            Keyframe(pose: stepRight, hold: 0.1, move: 0.7, label: "Small step with the right foot"),
        ])
    }

    // MARK: Carries

    static let farmerCarry = Exercise(
        id: "farmer_carry",
        name: "Farmer carry (one bell)",
        kind: .bell,
        why: "Simply walking with a heavy bell at your side trains your grip, upper back and core to hold you tall, and it undoes the slumped desk posture.",
        setup: [
            "Pick the bell up beside you with a hip hinge (hips back, flat back), like a deadlift with one hand.",
            "Stand tall, bell hanging at your side. Clear a straight path of 10 to 15 steps, or march in place if you are short on space.",
        ],
        cues: [
            "Stand as tall as you can: chest up, ribs over your hips, glutes lightly squeezed.",
            "Pull your shoulders down and slightly back, away from your ears. The bell side shoulder wants to creep up.",
            "Don't lean away from the bell. Imagine a wall pressing on the bell side of your body and you are pushing back against it.",
            "Take short, slow steps and breathe normally.",
            "Set the bell down with a hinge, then do the other hand.",
        ],
        mistakes: [
            "Leaning toward or away from the bell.",
            "Shrugging the bell-side shoulder up to your ear.",
            "Holding your breath.",
            "Taking big, fast steps so the bell swings.",
        ],
        safety: [
            "Clear the floor around you first.",
            "Never drop the bell from your hand. Lower it to the floor with control.",
        ],
        focus: [.core, .shoulders, .arms],
        motion: cfCarryMotion(tall: "Stand tall, shoulder down", swingFreeArm: true) {
            $0.bell = .right
            $0.armOutR = 8
        },
        startWeight: 3, repRange: 20...45, repStep: 5,
        category: .carry, level: .beginner,
        primary: [.forearms, .traps, .obliques],
        secondary: [.abs, .glutes, .upperBack, .quads],
        introWeek: 2, perSide: true, timed: true
    )

    static let frontRackCarry = Exercise(
        id: "front_rack_carry",
        name: "Front rack carry",
        kind: .bell,
        why: "Carrying the bell at your chest makes your core and upper back work to keep you from folding forward, which is just what hours at a desk teach you to do.",
        setup: [
            "Clean the bell up to your chest or lift it there with both hands, then let go with one: elbow tucked against your ribs, fist near your collarbone.",
            "The bell rests on the back of your forearm and against your chest and upper arm. Your free hand rests on your hip.",
        ],
        cues: [
            "Keep your elbow pressed into your ribs. The bell should feel stacked, not hanging off your wrist.",
            "Stand tall with your ribs down. Don't arch your lower back to balance the bell.",
            "Keep your wrist straight, not bent back.",
            "Walk slowly with short steps, or march in place, and breathe steadily.",
        ],
        mistakes: [
            "Letting the elbow flare out so the bell drops forward.",
            "Leaning back and arching your lower back.",
            "Bending the wrist back under the handle.",
            "Holding your breath.",
        ],
        safety: [
            "Start with a light bell until the rack position feels comfortable on your arm and ribs.",
            "If the bell bruises your forearm, wear long sleeves or roll a towel around the handle.",
        ],
        focus: [.core, .upperBack],
        motion: cfCarryMotion(tall: "Elbow tucked, bell racked, stand tall", swingFreeArm: false) {
            $0.bell = .right
            $0.armFwdR = 10; $0.armOutR = 0; $0.armTwistR = -30; $0.elbowR = 140
            $0.armFwdL = -8; $0.armOutL = 28; $0.armTwistL = -45; $0.elbowL = 75
        },
        startWeight: 2, repRange: 20...40, repStep: 5,
        category: .carry, level: .beginner,
        primary: [.abs, .obliques, .upperBack],
        secondary: [.traps, .frontDelts, .biceps, .forearms, .glutes],
        introWeek: 4, perSide: true, timed: true
    )

    static let overheadCarry = Exercise(
        id: "overhead_carry",
        name: "Overhead (waiter) carry",
        kind: .bell,
        why: "Walking with the bell locked out overhead teaches your shoulder to stay stable and your ribs to stay down. It is a great fix for a rounded upper back.",
        setup: [
            "Get the bell overhead: clean it to your shoulder, then press it up until your elbow is locked (or ask for a light first rep with both hands and let go with one).",
            "Arm straight, biceps near your ear, wrist straight, bell resting on the back of your forearm. Free hand on your hip.",
        ],
        cues: [
            "Press up into the bell as if you are trying to push the ceiling away. Your shoulder stays down and doesn't shrug.",
            "Ribs down, glutes tight. Don't lean back to balance the weight.",
            "Eyes forward. Take short, slow steps.",
            "If the bell starts to wobble or your elbow bends, stop and lower it safely.",
        ],
        mistakes: [
            "Leaning back and arching the lower back.",
            "Letting the elbow bend or drift forward.",
            "Shrugging the shoulder up to the ear.",
            "Walking fast and letting the bell swing.",
        ],
        safety: [
            "Use a light bell and stay in a clear space. If you lose control, step away and let the bell drop out in front of you, never behind.",
            "Stop if you feel a pinch in the shoulder or tingling in the arm.",
        ],
        focus: [.shoulders, .core],
        motion: cfCarryMotion(tall: "Arm locked out, ribs down", swingFreeArm: false) {
            $0.bell = .right
            $0.armFwdR = 178; $0.armOutR = 2; $0.elbowR = 2
            $0.armFwdL = -8; $0.armOutL = 28; $0.armTwistL = -45; $0.elbowL = 75
        },
        startWeight: 1, repRange: 15...30, repStep: 5,
        category: .carry, level: .intermediate,
        primary: [.frontDelts, .traps, .obliques],
        secondary: [.triceps, .abs, .upperBack, .forearms],
        introWeek: 6, perSide: true, timed: true
    )

    // MARK: Core

    /// Both arms for one point of the halo.
    private static func cfHaloPose(_ l: CFArm, _ r: CFArm) -> Pose {
        Pose.standing.with {
            cfArms(&$0, left: l, right: r)
            $0.bell = .both
            $0.legOut = 8
        }
    }

    /// Left arm at eight points around the head: chin, left front, left ear, left back, behind, right back, right ear, right front.
    /// The right arm at point `i` is the left arm at point `8 - i`, mirrored.
    private static let cfHaloArm: [CFArm] = [
        (90, 20, -60, 120), (80, 60, -45, 130), (80, 100, -30, 150), (-70, 50, -150, 150),
        (-70, 10, -135, 130), (-60, -30, -120, 110), (110, -30, -75, 100), (100, 0, -75, 110),
    ]

    private static let cfHaloLabels = [
        "Bell at your chin", "Start around the left", "Past your left ear", "Around the back",
        "Behind your head, ribs down", "Around the back", "Past your right ear", "Come back to your chin",
    ]

    static let halo = Exercise(
        id: "kb_halo",
        name: "Kettlebell halo",
        kind: .bell,
        why: "Circling the bell around your head loosens stiff shoulders and the upper back, and your core learns to stay still while your arms move.",
        setup: [
            "Stand tall, feet about shoulder-width apart, glutes lightly squeezed.",
            "Hold the bell upside down by the horns (the sides of the handle) at chin height, elbows pointing down.",
        ],
        cues: [
            "Circle the bell close around your head, passing by one ear, behind your neck, and past the other ear.",
            "Keep your head still and your ribs down. Don't lean back or push your chin forward.",
            "Keep the bell close to your body, and your elbows close to the bell.",
            "Breathe out as it passes behind you. Do half your reps each way.",
        ],
        mistakes: [
            "Leaning back to make room for the bell.",
            "Moving the head around the bell instead of keeping it still.",
            "Letting the bell drift away from your neck.",
            "Shrugging your shoulders up.",
        ],
        safety: [
            "Use a light bell and hold the handle firmly. A bell that slips would land near your head.",
            "Stop if you feel a pinch at the front of your shoulder.",
        ],
        focus: [.shoulders, .upperBack],
        motion: Motion(keyframes: (0..<8).map { i in
            Keyframe(
                pose: Library.cfHaloPose(Library.cfHaloArm[i], Library.cfHaloArm[(8 - i) % 8]),
                hold: i == 0 ? 0.4 : 0.05,
                move: 0.6,
                label: Library.cfHaloLabels[i]
            )
        }),
        startWeight: 1, repRange: 6...10, repStep: 2,
        category: .core, level: .beginner,
        primary: [.frontDelts, .rearDelts, .traps],
        secondary: [.upperBack, .triceps, .abs],
        introWeek: 3
    )

    /// Standing, both arms in the same shape, bell in the hand named by `bell`.
    private static func cfPassPose(_ arm: CFArm, bell: BellHold) -> Pose {
        Pose.standing.with {
            cfArms(&$0, left: arm, right: arm)
            $0.bell = bell
            $0.legOut = 8
        }
    }

    static let aroundTheBody = Exercise(
        id: "around_the_body",
        name: "Around-the-body pass",
        kind: .bell,
        why: "Passing the bell from hand to hand around your waist trains grip, coordination and a quiet, braced core.",
        setup: [
            "Stand tall, feet shoulder-width apart, knees soft.",
            "Hold the bell by the handle in your right hand at your side.",
        ],
        cues: [
            "Squeeze your glutes and stay tall. Your hips and shoulders don't move.",
            "Pass the bell behind your back to your left hand, then in front of you back to your right hand.",
            "Meet the bell with the other hand. Don't toss it.",
            "Keep your eyes forward and your breathing steady. Do half the reps each way.",
        ],
        mistakes: [
            "Twisting or swaying your body to move the bell.",
            "Rounding forward to pass the bell in front.",
            "Tossing the bell between hands instead of handing it off.",
            "Gripping the handle with a bent, tired wrist.",
        ],
        safety: [
            "Clear the space around you and use a bell you can hold securely. Don't do this barefoot on a slippery floor.",
            "If the bell slips, step away and let it land. Don't try to catch it.",
        ],
        focus: [.core, .arms],
        motion: Motion(keyframes: [
            Keyframe(pose: cfPassPose((10, 10, -165, 20), bell: .right), hold: 0.4, move: 0.9, label: "Bell in your right hand"),
            Keyframe(pose: cfPassPose((0, -10, -165, 40), bell: .left), hold: 0.3, move: 0.9, label: "Pass it behind your back"),
            Keyframe(pose: cfPassPose((10, 10, -165, 20), bell: .left), hold: 0.4, move: 0.9, label: "Left hand takes it"),
            Keyframe(pose: cfPassPose((40, -10, -165, 30), bell: .right), hold: 0.3, move: 0.9, label: "Pass it in front of you"),
        ]),
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .core, level: .beginner,
        primary: [.abs, .obliques],
        secondary: [.forearms, .frontDelts, .rearDelts, .glutes],
        introWeek: 2
    )

    /// Hinged stance for the figure 8. Each argument is the arm shape for that hand.
    private static func cfEightPose(left l: CFArm, right r: CFArm, bell: BellHold) -> Pose {
        Pose.standing.with {
            $0.legs(hip: 50, knee: 62)
            $0.lean = 50
            $0.legOut = 16
            $0.neck = -30
            cfArms(&$0, left: l, right: r)
            $0.bell = bell
        }
    }

    private static let cfEightOutside: CFArm = (5, 10, 0, 4)
    private static let cfEightFront: CFArm = (0, -15, 0, 5)
    private static let cfEightBehind: CFArm = (-20, -15, 0, 5)

    static let figureEight = Exercise(
        id: "figure_8",
        name: "Figure 8",
        kind: .bell,
        why: "Weaving the bell around and between your legs in a figure 8 builds a strong hinge position, grip and hand-to-hand coordination.",
        setup: [
            "Stand with your feet wider than your shoulders, toes turned out a little.",
            "Hinge: hips back, knees bent, back flat, chest forward. Hold the bell in your right hand outside your right leg.",
        ],
        cues: [
            "Stay in your hinge the whole time. Your torso height doesn't change.",
            "Swing the bell between your legs and take it with your left hand behind your thigh.",
            "Circle the bell around the outside of your left leg to the front, then pass it between your legs again.",
            "Keep a flat back and look at the floor a few feet ahead, not between your legs.",
            "Move smoothly and breathe normally. Do half the reps in each direction.",
        ],
        mistakes: [
            "Standing up and down as the bell goes around.",
            "Rounding your back to reach behind your leg.",
            "Letting the bell bang into your knees or shins.",
            "Dropping your head to watch the bell.",
        ],
        safety: [
            "Use a light bell. Sudden back pain means stop.",
            "Clear the floor around you in case you need to set the bell down quickly.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: cfEightPose(left: cfEightBehind, right: cfEightOutside, bell: .right), hold: 0.2, move: 0.9, label: "Bell outside your right leg"),
            Keyframe(pose: cfEightPose(left: cfEightBehind, right: cfEightFront, bell: .left), hold: 0.2, move: 0.9, label: "Pass it between your legs"),
            Keyframe(pose: cfEightPose(left: cfEightOutside, right: cfEightBehind, bell: .left), hold: 0.2, move: 0.9, label: "Circle outside your left leg"),
            Keyframe(pose: cfEightPose(left: cfEightFront, right: cfEightBehind, bell: .right), hold: 0.2, move: 0.9, label: "Pass it between your legs again"),
        ]),
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .core, level: .beginner,
        primary: [.glutes, .hamstrings, .obliques],
        secondary: [.abs, .lowerBack, .forearms, .quads],
        introWeek: 4
    )

    /// Sitting on the floor, knees up, leaning back, bell at the chest.
    private static func cfTwistPose(_ twist: Double) -> Pose {
        Pose.standing.with {
            $0.hipHeight = 0.11
            $0.legs(hip: 150, knee: 135)
            $0.legOut = 8
            $0.lean = -30
            $0.twist = twist
            cfArms(&$0, left: (35, 10, -60, 140), right: (35, 10, -60, 140))
            $0.bell = .both
        }
    }

    static let russianTwist = Exercise(
        id: "russian_twist",
        name: "Russian twist (seated)",
        kind: .bell,
        why: "Turning your ribcage side to side while seated trains the muscles at the sides of your core, which protect your lower back.",
        setup: [
            "Sit on the floor (or a mat) with your knees bent and your heels on the floor.",
            "Hold the bell upside down by the horns against your chest. Lean back until you feel your belly working, back long and chest up.",
        ],
        cues: [
            "Turn your chest and shoulders together to bring the bell toward one hip. Your arms are just carrying it.",
            "Turn your head with your chest so your eyes follow the bell.",
            "Keep your back long, not rounded, and your heels down.",
            "Pause for a second on each side, then turn to the other side. One rep is one turn.",
            "To make it harder later, lift your heels. Keep them down for now.",
        ],
        mistakes: [
            "Swinging only your arms while your chest stays still.",
            "Rounding your back and collapsing backward.",
            "Rushing from side to side so the bell yanks you around.",
            "Holding your breath.",
        ],
        safety: [
            "Lean back only as far as you can with a long spine. If your lower back hurts, sit up taller.",
            "Use a mat if the floor is hard.",
        ],
        focus: [.core],
        motion: Motion(keyframes: [
            Keyframe(pose: cfTwistPose(0), hold: 0.5, move: 1.0, label: "Lean back, bell at chest"),
            Keyframe(pose: cfTwistPose(45), hold: 0.6, move: 1.2, label: "Turn to the left"),
            Keyframe(pose: cfTwistPose(-45), hold: 0.6, move: 1.4, label: "Turn to the right"),
        ]),
        startWeight: 1, repRange: 10...20, repStep: 2,
        category: .core, level: .beginner,
        primary: [.obliques, .abs],
        secondary: [.lowerBack, .forearms],
        introWeek: 4
    )

    /// High plank: hands under shoulders, straight body, toes on the floor.
    private static let cfPlank = Pose.standing.with {
        $0.bodyPitch = 75
        $0.hipHeight = 0.407
        $0.legOut = 12
        cfArms(&$0, left: (0, 6, 0, 0), right: (0, 6, 0, 0))
    }

    static let plankPullThrough = Exercise(
        id: "plank_pull_through",
        name: "Plank pull-through",
        kind: .bell,
        why: "Dragging the bell under your body from a plank trains your core to stay level and still while one arm moves, so your hips don't twist.",
        setup: [
            "Get into a high plank (hands under shoulders, body in a straight line) with your feet a little wider than your hips.",
            "Place the bell on the floor beside your left hand, handle toward you.",
        ],
        cues: [
            "Squeeze your glutes and brace your belly so your hips stay level. They don't twist or rise.",
            "Reach your right hand under your body and take the handle.",
            "Drag the bell across the floor under you to the right side, then put your hand back down.",
            "Now reach the left hand under to pull it back. One pull is one rep.",
            "Slow and smooth, with a steady breath.",
        ],
        mistakes: [
            "Letting your hips swing sideways or lift as you reach.",
            "Shifting your whole body to one side to make room.",
            "Rushing the drag and letting the bell bump your wrist.",
            "Letting your lower back sag.",
        ],
        safety: [
            "Use a smooth floor and a mat for your hands. Keep your fingers clear of the bell as it slides.",
            "Drop to your knees if your form falls apart, and keep the same pull-through.",
        ],
        focus: [.core, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: cfPlank.with { $0.bell = .left }, hold: 0.6, move: 1.0, label: "Plank, bell by your left hand"),
            Keyframe(pose: cfPlank.with {
                $0.armFwdR = -15; $0.armOutR = -35
                $0.bell = .right
            }, hold: 0.5, move: 1.2, label: "Right hand reaches under, takes the bell"),
            Keyframe(pose: cfPlank.with { $0.bell = .right }, hold: 0.6, move: 1.0, label: "Drag it across, hips still"),
            Keyframe(pose: cfPlank.with {
                $0.armFwdL = -15; $0.armOutL = -35
                $0.bell = .left
            }, hold: 0.5, move: 1.2, label: "Left hand reaches under, takes the bell"),
        ]),
        startWeight: 1, repRange: 6...12, repStep: 2,
        category: .core, level: .intermediate,
        primary: [.abs, .obliques],
        secondary: [.frontDelts, .chest, .triceps, .glutes, .quads, .upperBack],
        introWeek: 6
    )

    /// Lying on your back, arms straight up holding the bell, legs as given.
    private static func cfDeadBugPose(_ legs: (inout Pose) -> Void) -> Pose {
        Pose.standing.with {
            $0.bodyPitch = -90
            $0.hipHeight = 0.13
            $0.legOut = 4
            cfArms(&$0, left: (180, -14, 0, 0), right: (180, -14, 0, 0))
            $0.bell = .both
            legs(&$0)
        }
    }

    static let deadBugBell = Exercise(
        id: "dead_bug_bell",
        name: "Dead bug with bell overhead",
        kind: .bell,
        why: "Moving your legs while your arms hold a bell steady teaches your core to keep your lower back flat, which is a safe base for every other move.",
        setup: [
            "Lie on your back on a mat. Hold the bell upside down by the horns, arms straight up over your chest.",
            "Lift your legs so your knees are above your hips and bent 90 degrees (like you are sitting on an invisible table).",
        ],
        cues: [
            "Press your lower back gently into the floor and keep it there the whole time.",
            "Slowly lower one leg out straight toward the floor, tapping the floor with your heel if you can, without your back arching.",
            "Bring it back up and lower the other leg. Move slowly and breathe out as the leg goes down.",
            "Keep the bell steady above your chest and your arms straight.",
        ],
        mistakes: [
            "Letting the lower back arch off the floor.",
            "Swinging the legs fast.",
            "Letting the bell drift toward your face.",
            "Holding your breath.",
        ],
        safety: [
            "Start with a very light bell. If your arms get tired, set the bell on your chest and hold it with both hands.",
            "Lower the leg only as far as your lower back stays flat.",
        ],
        focus: [.core],
        motion: Motion(keyframes: [
            Keyframe(pose: cfDeadBugPose { $0.legs(hip: 90, knee: 90) }, hold: 0.6, move: 1.0, label: "Knees over hips, bell up"),
            Keyframe(pose: cfDeadBugPose {
                $0.hipL = 90; $0.kneeL = 90
                $0.hipR = 8; $0.kneeR = 0
            }, hold: 0.6, move: 1.6, label: "Right leg lowers, back flat"),
            Keyframe(pose: cfDeadBugPose { $0.legs(hip: 90, knee: 90) }, hold: 0.6, move: 1.6, label: "Knees over hips again"),
            Keyframe(pose: cfDeadBugPose {
                $0.hipR = 90; $0.kneeR = 90
                $0.hipL = 8; $0.kneeL = 0
            }, hold: 0.6, move: 1.6, label: "Left leg lowers, back flat"),
        ]),
        startWeight: 0, repRange: 6...12, repStep: 2,
        category: .core, level: .beginner,
        primary: [.abs],
        secondary: [.obliques, .frontDelts, .triceps],
        introWeek: 3
    )

    // MARK: Full body

    /// The Turkish get-up with the bell in the left hand. The left arm stays straight up the whole way.
    private static func cfGetUp(_ change: (inout Pose) -> Void) -> Pose {
        Pose.standing.with {
            $0.armFwdL = 180; $0.armOutL = 0; $0.armTwistL = 0; $0.elbowL = 0
            $0.bell = .left
            change(&$0)
        }
    }

    /// Lying on your back, left knee bent with the foot flat, right leg out to the side, right arm out at 45 degrees.
    private static let cfGetUpLie = cfGetUp {
        $0.bodyPitch = -90; $0.hipHeight = 0.12; $0.legOut = 18
        $0.hipL = 62; $0.kneeL = 132; $0.hipR = 3; $0.kneeR = 0
        $0.armFwdR = 90; $0.armOutR = 45; $0.elbowR = 0
    }

    /// Up on the right elbow.
    private static let cfGetUpElbow = cfGetUp {
        $0.bodyPitch = -90; $0.hipHeight = 0.12; $0.legOut = 18; $0.lean = 22
        $0.hipL = 62; $0.kneeL = 132; $0.hipR = 3; $0.kneeR = 0
        $0.armFwdR = 0; $0.armOutR = 18; $0.armTwistR = 90; $0.elbowR = 90
    }

    /// Posted on the right hand with the arm straight.
    private static let cfGetUpPost = cfGetUp {
        $0.bodyPitch = -90; $0.hipHeight = 0.12; $0.legOut = 18; $0.lean = 57
        $0.hipL = 62; $0.kneeL = 132; $0.hipR = 3; $0.kneeR = 0
        $0.armFwdR = -5; $0.armOutR = 25; $0.elbowR = 0
    }

    /// Hips lifted high: left foot and right heel on the floor, right hand posted.
    private static let cfGetUpBridge = cfGetUp {
        $0.bodyPitch = -90; $0.hipHeight = 0.46; $0.legOut = 18; $0.lean = 11
        $0.hipL = 6; $0.kneeL = 98; $0.hipR = -26; $0.kneeR = 0
        $0.armFwdR = 0; $0.armOutR = 12; $0.elbowR = 0
    }

    /// The right leg sweeps back under the hips.
    private static let cfGetUpSweep = cfGetUp {
        $0.bodyPitch = -75; $0.hipHeight = 0.40; $0.legOut = 18; $0.lean = 0
        $0.hipL = 28; $0.kneeL = 108; $0.hipR = -40; $0.kneeR = 125
        $0.armFwdR = 0; $0.armOutR = 12; $0.elbowR = 0
    }

    /// Knee, foot and hand on the floor, chest over the hand.
    private static let cfGetUpTripod = cfGetUp {
        $0.hipHeight = 0.30; $0.legOut = 14; $0.lean = 62
        $0.hipL = 114; $0.kneeL = 92; $0.hipR = 57; $0.kneeR = 147
        $0.armFwdR = 0; $0.armOutR = 12; $0.elbowR = 0
    }

    /// Half-kneeling, chest tall, hand off the floor.
    private static let cfGetUpKneel = cfGetUp {
        $0.hipHeight = 0.5; $0.legOut = 10; $0.lean = 5
        $0.hipL = 88; $0.kneeL = 92; $0.hipR = 0; $0.kneeR = 92
        $0.armFwdR = 0; $0.armOutR = 10; $0.elbowR = 6
    }

    private static let cfGetUpStand = cfGetUp {
        $0.hipHeight = 0.94; $0.legOut = 8
        $0.armFwdR = 0; $0.armOutR = 20; $0.elbowR = 6
    }

    static let turkishGetUp = Exercise(
        id: "turkish_get_up",
        name: "Turkish get-up",
        kind: .bell,
        why: "Standing up from the floor with a bell held overhead trains nearly every muscle in your body, plus shoulder stability, balance and control. Learn it in small steps with a very light bell.",
        setup: [
            "Lie on your back. Bend your left knee with the foot flat on the floor. Straighten your right leg and put your right arm on the floor, both about 45 degrees out from your body.",
            "Hold the bell in your left hand and press it straight up over your shoulder. Your wrist is straight and your eyes stay on the bell for the whole movement.",
        ],
        cues: [
            "Step 1: Press your left foot into the floor and roll up onto your right elbow. Keep your left arm straight up.",
            "Step 2: Push your right hand into the floor and sit up tall onto your straight right arm.",
            "Step 3: Push through your left foot and your right hand and lift your hips high, like a bridge.",
            "Step 4: Sweep your right leg back and under you until your right knee, left foot and right hand are all on the floor.",
            "Step 5: Lift your chest and your right hand and come up to half-kneeling, then stand up with the bell still locked out overhead. Reverse every step to go back down.",
        ],
        mistakes: [
            "Letting your bell arm bend or drift.",
            "Rushing, so you skip a step or lose balance.",
            "Taking your eyes off the bell.",
            "Using a bell that is too heavy to control with one arm.",
        ],
        safety: [
            "Learn each step with no weight (a fist, or a shoe on your fist) before you add a bell. Use the lightest bell for your first weeks.",
            "If you lose control, bend your arm and let the bell fall forward to the floor, away from you. Never try to catch it.",
            "Practice on a mat with plenty of room around you.",
        ],
        focus: [.core, .shoulders, .glutes],
        motion: Motion(keyframes: [
            Keyframe(pose: cfGetUpLie, hold: 0.9, move: 1.4, label: "Lie back, bell pressed straight up"),
            Keyframe(pose: cfGetUpElbow, hold: 0.7, move: 1.4, label: "Roll up onto your right elbow"),
            Keyframe(pose: cfGetUpPost, hold: 0.7, move: 1.4, label: "Post up onto your straight right hand"),
            Keyframe(pose: cfGetUpBridge, hold: 0.7, move: 1.4, label: "Lift your hips high"),
            Keyframe(pose: cfGetUpSweep, hold: 0.5, move: 1.4, label: "Sweep your right leg back"),
            Keyframe(pose: cfGetUpTripod, hold: 0.7, move: 1.4, label: "Knee, foot and hand on the floor"),
            Keyframe(pose: cfGetUpKneel, hold: 0.7, move: 1.4, label: "Lift your chest into half-kneeling"),
            Keyframe(pose: cfGetUpStand, hold: 1.0, move: 1.4, label: "Stand tall, bell locked out"),
            Keyframe(pose: cfGetUpKneel, hold: 0.4, move: 1.4, label: "Reverse: step back to half-kneeling"),
            Keyframe(pose: cfGetUpTripod, hold: 0.4, move: 1.4, label: "Reverse: hand to the floor"),
            Keyframe(pose: cfGetUpSweep, hold: 0.4, move: 1.4, label: "Reverse: sweep the leg back out"),
            Keyframe(pose: cfGetUpBridge, hold: 0.4, move: 1.4, label: "Reverse: hips up"),
            Keyframe(pose: cfGetUpPost, hold: 0.4, move: 1.4, label: "Reverse: lower your hips"),
            Keyframe(pose: cfGetUpElbow, hold: 0.4, move: 1.4, label: "Reverse: down to the elbow"),
        ]),
        startWeight: 0, repRange: 1...3, repStep: 1,
        category: .fullBody, level: .advanced,
        primary: [.abs, .obliques, .frontDelts, .glutes, .quads],
        secondary: [.triceps, .upperBack, .traps, .hamstrings, .forearms, .chest],
        introWeek: 9, perSide: true
    )

    private static let cfWindmillStand = Pose.standing.with {
        $0.legOut = 16
        cfArms(&$0, left: (180, 0, 0, 5), right: (-8, 28, -45, 75))
        $0.bell = .left
    }

    private static let cfWindmillBend = Pose.standing.with {
        $0.legs(hip: 65, knee: 18)
        $0.lean = 72
        $0.twist = 80
        $0.legOut = 16
        $0.neck = -30
        cfArms(&$0, left: (150, 60, -45, 5), right: (-60, 65, 0, 0))
        $0.bell = .left
    }

    static let windmill = Exercise(
        id: "windmill",
        name: "Windmill",
        kind: .bell,
        why: "A deep, controlled hip hinge with a bell locked out overhead: it loosens your hips and hamstrings and trains your shoulder and the sides of your core. Use a very light bell.",
        setup: [
            "Stand with your feet a little wider than your shoulders, both toes turned about 45 degrees to the right (away from the bell).",
            "Get the bell overhead in your left hand with your arm locked straight. Your right hand rests on your right hip.",
        ],
        cues: [
            "Keep your eyes on the bell the entire time.",
            "Push your left hip out to the side and back, and start to hinge forward. Your left (bell side) leg stays almost straight.",
            "Slide your right hand down the front of your right leg toward your shin as you hinge. Turn your chest up toward the bell.",
            "Stop where your back is still flat and the bell arm is still vertical and locked. Squeeze your glutes to come back up.",
        ],
        mistakes: [
            "Bending sideways at the waist instead of hinging at the hips.",
            "Letting the bell arm bend or lean.",
            "Rounding your back to reach your hand lower.",
            "Locking your knees hard.",
        ],
        safety: [
            "Practice the movement with no weight (or a very light bell) before you go heavier.",
            "Only reach as low as you can keep control. A hand on your thigh is fine.",
            "If you ever feel the bell arm give out, step forward and let it go to the floor away from you.",
        ],
        focus: [.core, .hamstrings, .glutes],
        motion: Motion(keyframes: [
            Keyframe(pose: cfWindmillStand, hold: 0.9, move: 1.8, label: "Bell locked out overhead"),
            Keyframe(pose: cfWindmillBend, hold: 0.8, move: 1.8, label: "Hips out, hinge, hand slides down the leg"),
        ]),
        startWeight: 0, repRange: 3...6, repStep: 1,
        category: .fullBody, level: .advanced,
        primary: [.obliques, .glutes, .hamstrings],
        secondary: [.frontDelts, .traps, .upperBack, .lowerBack, .adductors],
        introWeek: 11, perSide: true
    )

    private static let cfThrusterRack = Pose.standing.with {
        cfArms(&$0, left: (20, -18, 0, 130), right: (20, -18, 0, 130))
        $0.bell = .both
        $0.legOut = 12
    }

    static let gobletThruster = Exercise(
        id: "goblet_thruster",
        name: "Goblet thruster (squat to press)",
        kind: .bell,
        why: "A squat that flows straight into an overhead press: your legs drive the bell up so your shoulders and core finish the job. It is a strong all-round strength and conditioning move.",
        setup: [
            "Hold the bell upside down by the horns at your chest, elbows pointing down.",
            "Feet shoulder-width apart, toes turned out a little.",
        ],
        cues: [
            "Squat down between your heels with your chest up and the bell close to you.",
            "Drive up through your whole foot and squeeze your glutes to stand.",
            "As you pass the halfway point, let the leg drive carry the bell up and press it straight overhead.",
            "Lock out with your biceps near your ears and your ribs down.",
            "Lower the bell back to your chest with control and go straight into the next squat.",
        ],
        mistakes: [
            "Pressing with your arms only and ignoring the leg drive.",
            "Leaning back to push the bell overhead.",
            "Heels lifting or knees caving in during the squat.",
            "Dropping the bell onto your collarbones as you lower it.",
        ],
        safety: [
            "Start with a light bell. Pressing overhead is harder than squatting.",
            "Keep your wrists straight and your elbows under the bell, and stop if you feel a pinch in the shoulder.",
        ],
        focus: [.quads, .glutes, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: cfThrusterRack.with {
                $0.legs(hip: 90, knee: 112)
                $0.lean = 30
            }, hold: 0.4, move: 1.3, label: "Squat down, chest up"),
            Keyframe(pose: cfThrusterRack, hold: 0.3, move: 0.9, label: "Drive up through your feet"),
            Keyframe(pose: cfThrusterRack.with {
                cfArms(&$0, left: (178, -14, 0, 4), right: (178, -14, 0, 4))
            }, hold: 0.6, move: 0.9, label: "Press the bell overhead"),
            Keyframe(pose: cfThrusterRack, hold: 0.3, move: 1.0, label: "Lower the bell to your chest"),
        ]),
        startWeight: 1, repRange: 5...10, repStep: 1,
        category: .fullBody, level: .intermediate,
        primary: [.quads, .glutes, .frontDelts],
        secondary: [.triceps, .abs, .hamstrings, .traps, .upperBack],
        introWeek: 6
    )
}
