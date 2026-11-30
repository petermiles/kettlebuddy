import Foundation

/// Swings, cleans, hinges, squats and lunges: the lower-body half of the library.
/// Wire `lowerBodyMoves` into `Library.all` and `lowerBodyVideos` into the video lookup.
extension Library {
    static let lowerBodyMoves: [Exercise] = [
        oneArmSwing, handToHandSwing, kbClean, kbHighPull, kbSnatch,
        romanianDeadlift, sumoDeadlift, suitcaseDeadlift, kbGluteBridge,
        rackFrontSquat, gobletReverseLunge, splitSquat, cossackLunge, gobletStepUp, sumoSquat,
    ]

    /// Exercise id -> YouTube video id.
    static let lowerBodyVideos: [String: String] = [
        "one_arm_swing": "6Y_UfZPKxqQ",        // ONE ARM KETTLEBELL SWING - Pavel Tsatsouline, Strong And Fit (0:29)
        "hand_to_hand_swing": "6yCoAL9UTiQ",   // Kettlebell Hand-to-Hand Swing Tutorial for Beginners, Pro Kettlebell (1:53)
        "kb_clean": "H4C21y08Wfw",             // How to do Kettlebell Clean / Easy Kettlebell Clean Drill, Pavel Krotov (1:23)
        "kb_high_pull": "dArcGB0aPlE",         // Kettlebell High Pull - How To Coach, Alloy Personal Training Franchise (1:26)
        "kb_snatch": "mNwesiSdWgs",            // How to learn Kettlebell Snatch - Easy Drill / Stop banging your wrist, Pavel Krotov (1:56)
        "romanian_deadlift": "gPfeX00wtvU",    // Kettlebell Romanian Deadlift, Elliott Upton - Elements Online Coaching (0:55)
        "sumo_deadlift": "sGNMEtZCkRY",        // How To: Kettlebell Sumo Deadlift, ScottHermanFitness (1:50)
        "suitcase_deadlift": "SuNgD0x2U6U",    // Single Leg Kettlebell Romanian Deadlift, Elliott Upton - Elements Online Coaching (1:03)
        "kb_glute_bridge": "Yao9ShODVZA",      // The Kettlebell Glute Bridge For Bigger, Stronger Glutes, Dr. Carl Baird (1:16)
        "rack_front_squat": "KMTtjpt4km8",     // Front Rack Squats with Kettlebell, Physio Room Co (0:22)
        "goblet_reverse_lunge": "EF84tkiom8E", // Kettlebell Goblet Reverse Lunge, Grown Strong (0:15)
        "split_squat": "le_DuA3gHfc",          // How To Do A Kettlebell Split Squat, Girls Gone Strong (1:42)
        "cossack_lunge": "244uRkU-AH4",        // Goblet Cossack Squat, Functional Effect Fitness & Rehabilitation (0:26)
        "goblet_step_up": "2K83PQBb_bM",       // Goblet Step Up, Mike Boyle Strength & Conditioning (0:29)
        "sumo_squat": "3h1A9GfB07w",           // How To Do a Kettlebell Sumo Squat | Exercise Guide, Bodybuilding.com (1:02)
    ]

    // MARK: Poses shared by several lower-body moves

    // Every move here runs on IK: `lbBody` places the pelvis and the feet, hands are targets in the floor frame.

    /// A floor-frame point fixed to the torso. `local` is in the spine's frame at the base of the ribcage
    /// (x left, y up the spine, z forward); the shoulders sit at (±0.19, 0.27, 0). Mirrors the rig's spine:
    /// 0.08 above the pelvis, 0.24 up to the ribcage, half the lean at each joint.
    private static func lbTorso(_ pelvis: P3, lean: Double, curve: Double = 0, pitch: Double = 0, _ local: P3) -> P3 {
        func tilt(_ deg: Double, _ v: P3) -> P3 {
            let a = deg * .pi / 180
            return P3(v.x, v.y * cos(a) - v.z * sin(a), v.y * sin(a) + v.z * cos(a))
        }
        let mid = pitch + lean / 2
        return pelvis + tilt(pitch, P3(0, 0.08, 0)) + tilt(mid, P3(0, 0.24, 0)) + tilt(mid + lean / 2 + curve, local)
    }

    /// Pelvis, torso lean (head looks ahead) and both feet. Feet are floor points under the ankles.
    private static func lbBody(_ pelvis: P3, lean: Double = 0,
                               footL: P3 = P3(0.12, 0, 0), footR: P3 = P3(-0.12, 0, 0)) -> Pose {
        Pose.standing.with {
            $0.pelvisAt = pelvis; $0.lean = lean; $0.neck = -0.4 * lean
            $0.footL = footL; $0.footR = footR
        }
    }

    private enum SwingStage { case hike, rise, top, drop }

    /// The swing family's body and working arm (`hand`) at one stage of the ballistic arc. The free arm goes out to
    /// the side for balance unless `freeArm` is false (the caller then targets it). `elbow` sets the working elbow.
    private static func lbSwing(_ stage: SwingStage, hand: BellHold, elbow: P3? = nil, freeArm: Bool = true) -> Pose {
        let s: Double = hand == .left ? 1 : -1
        let feet = (P3(0.26, 0, 0), P3(-0.26, 0, 0))
        let body: Pose
        let at: P3
        switch stage {
        case .hike: // hips back, bell high between the thighs behind the knees
            body = lbBody(P3(0, 0.68, -0.28), lean: 62, footL: feet.0, footR: feet.1)
            at = P3(0.04, 0.54, -0.15)
        case .rise: // hips driving through, bell passing the knees
            body = lbBody(P3(0, 0.86, -0.06), lean: 25, footL: feet.0, footR: feet.1)
            at = P3(0.10, 0.86, 0.32)
        case .top: // standing tall, glutes tight, bell floating at chest height
            body = lbBody(P3(0, 0.925, 0.03), lean: -2, footL: feet.0, footR: feet.1)
            at = P3(0.12, 1.38, 0.62)
        case .drop: // bell falling back, arm straight, hips starting to hinge
            body = lbBody(P3(0, 0.80, -0.14), lean: 38, footL: feet.0, footR: feet.1)
            at = P3(0.10, 0.72, 0.20)
        }
        return body.with {
            let h = P3(s * at.x, at.y, at.z)
            if hand == .left { $0.handL = h; $0.elbowDirL = elbow } else { $0.handR = h; $0.elbowDirR = elbow }
            $0.bell = hand; $0.hang = .alongArm
            if freeArm {
                if hand == .left { $0.armFwdR = 0; $0.armOutR = 40 } else { $0.armFwdL = 0; $0.armOutL = 40 }
            }
        }
    }

    /// `free` hand (not holding the bell) hovering out to the side at about shoulder height.
    private static func lbFreeHand(_ pose: Pose, _ free: BellHold) -> Pose {
        let s: Double = free == .left ? 1 : -1
        return pose.with {
            let at = lbTorso($0.pelvisAt ?? P3(0, 0.9, 0), lean: $0.lean, P3(s * 0.60, -0.18, 0.04))
            if free == .left { $0.handL = at; $0.elbowDirL = P3(1, -1, -0.3) } else { $0.handR = at; $0.elbowDirR = P3(-1, -1, -0.3) }
        }
    }

    /// Both hands on one handle at `at`, bell hanging from them.
    private static func lbHold(_ pose: Pose, _ at: P3) -> Pose {
        pose.with { $0.grip(at); $0.bell = .both; $0.hang = .hanging }
    }

    /// Bell racked at the right shoulder: elbow tucked to the ribs, fist by the collarbone, left arm out for balance.
    private static func lbRack(_ pose: Pose) -> Pose {
        pose.with {
            $0.handR = lbTorso($0.pelvisAt ?? P3(0, 0.9, 0), lean: $0.lean, P3(-0.12, 0.14, 0.15))
            $0.elbowDirR = P3(-0.15, -1, -0.1)
            $0.armFwdL = 8; $0.armOutL = 35
            $0.bell = .right; $0.hang = .rack
        }
    }

    /// Bell at the chest by the horns, elbows down (the goblet hold).
    private static func lbGoblet(_ pose: Pose) -> Pose {
        pose.with {
            $0.grip(lbTorso($0.pelvisAt ?? P3(0, 0.9, 0), lean: $0.lean, P3(0, 0.16, 0.2)), width: 0.1)
            $0.elbowDirL = P3(0.4, -1, -0.1); $0.elbowDirR = P3(-0.4, -1, -0.1)
            $0.bell = .both; $0.hang = .hanging
        }
    }

    // MARK: Ballistics

    static let oneArmSwing = Exercise(
        id: "one_arm_swing",
        name: "One-arm kettlebell swing",
        kind: .bell,
        why: "The two-hand swing with one hand. The bell tries to twist you, so your core and shoulder work to keep you straight.",
        setup: [
            "Clear about 6 ft in front of and behind you. Bell on the floor about a foot in front of your toes.",
            "Hinge and grab the handle with one hand. Your free hand stays out to the side, shoulders level.",
        ],
        cues: [
            "Hike it back high between your thighs, like a football snap. Your forearm brushes your inner thigh.",
            "Snap your hips forward and squeeze your glutes hard. Your arm is just a rope: the hips throw the bell.",
            "The bell floats to about chest height. Don't let it twist you: hips and shoulders stay square.",
            "Let it fall. Wait until your forearm reaches your hips, then hinge back.",
            "To stop: hike it back one last time and set it down. Swap hands between sets.",
        ],
        mistakes: [
            "Letting the bell twist your shoulders and hips around.",
            "Lifting the bell with your arm and shoulder instead of your hips.",
            "Shrugging the working shoulder up toward your ear.",
        ],
        safety: [
            "Only start once the two-hand swing feels easy and steady. Stop the set when your form gets sloppy.",
            "Keep the working shoulder pulled down away from your ear, and your gaze forward and down. This matters with a tight neck.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbSwing(.hike, hand: .right), hold: 0.1, move: 0.35, label: "Hike back"),
            Keyframe(pose: lbSwing(.rise, hand: .right), hold: 0, move: 0.2, label: "Snap hips"),
            Keyframe(pose: lbSwing(.top, hand: .right), hold: 0.15, move: 0.3, label: "Bell floats"),
            Keyframe(pose: lbSwing(.drop, hand: .right), hold: 0, move: 0.3, label: "Let it fall"),
        ]),
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .ballistic, level: .beginner,
        primary: [.glutes, .hamstrings],
        secondary: [.lowerBack, .abs, .obliques, .forearms, .upperBack, .frontDelts],
        introWeek: 4, perSide: true
    )

    static let handToHandSwing = Exercise(
        id: "hand_to_hand_swing",
        name: "Hand-to-hand swing",
        kind: .bell,
        why: "A swing where you pass the bell to your other hand at the top. It trains the same hinge and teaches you to stay square while the load changes sides.",
        setup: [
            "Clear about 6 ft in front of and behind you. Bell on the floor a foot in front of your toes.",
            "Hinge and take the handle in your right hand. Your left hand waits out to the side.",
        ],
        cues: [
            "Hike the bell back high between your thighs and snap your hips forward, just like the swing.",
            "At the top the bell floats and feels weightless. Let go and catch it with your other hand there. Reach for it, don't grab at it.",
            "Let it fall and hike back with the new hand. Hips and shoulders stay square.",
            "Switch hands on every rep and breathe out sharply at the top.",
        ],
        mistakes: [
            "Pulling the bell up with your arm, so it never floats at the top.",
            "Reaching down to meet the bell instead of catching it at the top.",
            "Twisting your body each time you switch hands.",
        ],
        safety: [
            "Begin only once one-arm swings feel steady, and start with a light bell. A dropped bell hurts feet and floors.",
            "Keep your feet and anything breakable out of the bell's path.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            // Right hand holds, left reaches in at the float, then the left hand holds.
            Keyframe(pose: lbFreeHand(lbSwing(.hike, hand: .right, freeArm: false), .left), hold: 0.05, move: 0.3, label: "Hike back"),
            Keyframe(pose: lbFreeHand(lbSwing(.rise, hand: .right, freeArm: false), .left), hold: 0, move: 0.2, label: "Snap hips"),
            Keyframe(pose: lbSwing(.top, hand: .right, freeArm: false).with {
                $0.handR = P3(-0.02, 1.38, 0.60); $0.handL = P3(0.15, 1.34, 0.54)
                $0.elbowDirL = P3(1, -0.3, -0.3)
            }, hold: 0, move: 0.12, label: "Bell floats, other hand reaches in"),
            Keyframe(pose: lbSwing(.top, hand: .right, freeArm: false).with {
                $0.handR = P3(-0.02, 1.38, 0.60); $0.handL = P3(0.02, 1.38, 0.60)
                $0.elbowDirL = P3(1, -0.3, -0.3)
            }, hold: 0, move: 0.02, label: "Both hands on the handle"),
            Keyframe(pose: lbSwing(.top, hand: .left, freeArm: false).with {
                $0.handR = P3(-0.02, 1.38, 0.60); $0.handL = P3(0.02, 1.38, 0.60)
                $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 0.08, move: 0.22, label: "Catch it with the other hand"),
            Keyframe(pose: lbFreeHand(lbSwing(.drop, hand: .left, freeArm: false), .right), hold: 0, move: 0.3, label: "Let it fall"),
            // And back the other way.
            Keyframe(pose: lbFreeHand(lbSwing(.hike, hand: .left, freeArm: false), .right), hold: 0.05, move: 0.3, label: "Hike back"),
            Keyframe(pose: lbFreeHand(lbSwing(.rise, hand: .left, freeArm: false), .right), hold: 0, move: 0.2, label: "Snap hips"),
            Keyframe(pose: lbSwing(.top, hand: .left, freeArm: false).with {
                $0.handL = P3(0.02, 1.38, 0.60); $0.handR = P3(-0.15, 1.34, 0.54)
                $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 0, move: 0.12, label: "Bell floats, other hand reaches in"),
            Keyframe(pose: lbSwing(.top, hand: .left, freeArm: false).with {
                $0.handL = P3(0.02, 1.38, 0.60); $0.handR = P3(-0.02, 1.38, 0.60)
                $0.elbowDirR = P3(-1, -0.3, -0.3)
            }, hold: 0, move: 0.02, label: "Both hands on the handle"),
            Keyframe(pose: lbSwing(.top, hand: .right, freeArm: false).with {
                $0.handL = P3(0.02, 1.38, 0.60); $0.handR = P3(-0.02, 1.38, 0.60)
                $0.elbowDirL = P3(1, -0.3, -0.3)
            }, hold: 0.08, move: 0.22, label: "Catch it with the other hand"),
            Keyframe(pose: lbFreeHand(lbSwing(.drop, hand: .right, freeArm: false), .left), hold: 0, move: 0.3, label: "Let it fall"),
        ]),
        startWeight: 2, repRange: 10...20, repStep: 2,
        category: .ballistic, level: .intermediate,
        primary: [.glutes, .hamstrings],
        secondary: [.lowerBack, .abs, .obliques, .forearms, .upperBack, .frontDelts],
        introWeek: 6
    )

    static let kbClean = Exercise(
        id: "kb_clean",
        name: "Kettlebell clean",
        kind: .bell,
        why: "Brings the bell from the floor to your shoulder (the rack position) with a hip snap. It sets you up for front squats and presses.",
        setup: [
            "Bell on the floor about a foot in front of your toes. Hinge and take the handle in one hand, thumb pointing back.",
            "Your free hand stays out to the side for balance.",
        ],
        cues: [
            "Hike the bell back between your thighs, just like a swing.",
            "Snap your hips forward and keep your elbow close to your ribs. The bell travels up close to your body, not out in a wide arc.",
            "Keep your fingers loose so the handle can turn in your hand as the bell flips over your wrist.",
            "Catch it in the rack: elbow on your ribs, fist by your collarbone, bell resting on the back of your forearm.",
            "To lower it, let the bell fall, hinge your hips back and swing it back between your thighs.",
        ],
        mistakes: [
            "Letting the bell swing wide, so it crashes into your forearm.",
            "Curling the bell up with your arm instead of snapping your hips.",
            "Gripping the handle hard so the bell can't turn in your hand.",
            "Shrugging your shoulder up to your ear in the rack.",
        ],
        safety: [
            "Use a light bell and wear long sleeves while you learn: a bad catch bruises the forearm.",
            "Get comfortable with the swing first. The clean is a swing that ends at your shoulder.",
        ],
        focus: [.glutes, .hamstrings, .upperBack, .arms],
        motion: Motion(keyframes: [
            Keyframe(pose: lbSwing(.hike, hand: .right, elbow: P3(-0.5, -0.6, -0.6)), hold: 0.3, move: 0.35, label: "Hike back"),
            Keyframe(pose: lbSwing(.rise, hand: .right, elbow: P3(-0.5, -0.6, -0.6)), hold: 0, move: 0.2, label: "Snap hips"),
            Keyframe(pose: lbBody(P3(0, 0.925, 0.03), lean: -2, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0)).with {
                $0.handR = P3(-0.15, 1.10, 0.22); $0.elbowDirR = P3(-0.2, -1, -0.5)
                $0.armFwdL = 0; $0.armOutL = 40
                $0.bell = .right; $0.hang = .rack
            }, hold: 0, move: 0.2, label: "Elbow tight to your ribs, bell close"),
            Keyframe(pose: lbRack(lbBody(P3(0, 0.91, 0.02), lean: -2, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0))),
                     hold: 0.9, move: 0.4, label: "Catch it in the rack"),
            Keyframe(pose: lbSwing(.drop, hand: .right, elbow: P3(-0.5, -0.6, -0.6)).with { $0.handR = P3(-0.10, 0.80, 0.30) }, hold: 0, move: 0.3, label: "Let it fall"),
        ]),
        startWeight: 1, repRange: 5...8, repStep: 1,
        category: .ballistic, level: .intermediate,
        primary: [.glutes, .hamstrings],
        secondary: [.upperBack, .traps, .biceps, .forearms, .frontDelts, .abs],
        introWeek: 5, perSide: true
    )

    static let kbHighPull = Exercise(
        id: "kb_high_pull",
        name: "Kettlebell high pull",
        kind: .bell,
        why: "A swing that ends with your elbow pulling high, so your upper back and rear shoulders work along with your hips.",
        setup: [
            "Bell on the floor about a foot in front of your toes. Hinge and take the handle in one hand.",
            "Your free hand stays out to the side.",
        ],
        cues: [
            "Hike the bell back, then snap your hips forward as in a swing.",
            "As the bell rises, pull your elbow up and out to the side, higher than your wrist.",
            "Pull with the muscles between your shoulder blades. Keep your shoulder down, not shrugged to your ear.",
            "At the top your hand is near your chest and your elbow is about level with your shoulder. The bell stays in front of you.",
            "Let it fall straight back down and hinge for the next rep.",
        ],
        mistakes: [
            "Curling the bell up with your arm. The hips should do most of the work.",
            "Shrugging your shoulder toward your ear.",
            "Pulling the bell in to your face instead of keeping it in front of your chest.",
        ],
        safety: [
            "Use a light bell. If your neck tightens or the front of your shoulder pinches, stop the set.",
            "Keep your chin level and your head still. Don't crane your neck forward to follow the bell.",
        ],
        focus: [.glutes, .upperBack, .shoulders],
        motion: Motion(keyframes: [
            Keyframe(pose: lbSwing(.hike, hand: .right, elbow: P3(-1, 0.1, -0.3)), hold: 0.2, move: 0.35, label: "Hike back"),
            Keyframe(pose: lbSwing(.rise, hand: .right, elbow: P3(-1, 0.1, -0.3)), hold: 0, move: 0.2, label: "Snap hips"),
            Keyframe(pose: lbBody(P3(0, 0.925, 0.03), lean: -2, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0)).with {
                $0.handR = P3(-0.32, 1.32, 0.20); $0.elbowDirR = P3(-1, 0.5, -0.3)
                $0.armFwdL = 0; $0.armOutL = 40
                $0.bell = .right; $0.hang = .hanging
            }, hold: 0.5, move: 0.35, label: "Elbow high and out, bell at your chest"),
            Keyframe(pose: lbSwing(.drop, hand: .right, elbow: P3(-1, 0.1, -0.3)), hold: 0, move: 0.3, label: "Let it fall"),
        ]),
        startWeight: 2, repRange: 5...10, repStep: 1,
        category: .ballistic, level: .intermediate,
        primary: [.glutes, .traps, .upperBack],
        secondary: [.hamstrings, .rearDelts, .biceps, .forearms, .abs],
        introWeek: 6, perSide: true
    )

    static let kbSnatch = Exercise(
        id: "kb_snatch",
        name: "Kettlebell snatch",
        kind: .bell,
        why: "Swings the bell from the floor to overhead in one smooth move. It builds full-body power and overhead strength. An advanced move for later.",
        setup: [
            "Check the space overhead: no ceiling fan or light. Clear about 8 ft in front of and behind you.",
            "Bell on the floor a foot in front of your toes. Hinge and take the handle in one hand. Your free hand stays out to the side.",
        ],
        cues: [
            "Hike back like a swing, then snap your hips forward.",
            "Keep the bell close: your hand travels up past your face in a straight line, not an arc out in front.",
            "At the top, punch your hand up through the handle so the bell turns over and settles on the back of your forearm.",
            "Lock out with your biceps by your ear, ribs down and glutes squeezed. Don't lean back.",
            "To lower it, guide the bell down in front of your face and let it fall back into the hike.",
        ],
        mistakes: [
            "Pulling the bell up with your arm so it loops out wide and crashes onto your forearm.",
            "Leaning back or arching your lower back to lock out.",
            "Not punching through at the top, so the bell bangs your wrist.",
        ],
        safety: [
            "Only for later, once your swing, clean and wall angels feel easy and your arm goes overhead without pinching.",
            "Use a light bell, and set it down rather than fighting a bad rep.",
        ],
        focus: [.glutes, .hamstrings, .shoulders, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbSwing(.hike, hand: .right, elbow: P3(-0.5, -0.4, -0.6)), hold: 0.3, move: 0.35, label: "Hike back"),
            Keyframe(pose: lbSwing(.rise, hand: .right, elbow: P3(-0.5, -0.4, -0.6)), hold: 0, move: 0.2, label: "Snap hips"),
            Keyframe(pose: lbBody(P3(0, 0.925, 0.03), lean: -2, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0)).with {
                $0.handR = P3(-0.20, 1.42, 0.30); $0.elbowDirR = P3(-1, 0.2, -0.3)
                $0.armFwdL = 0; $0.armOutL = 40
                $0.bell = .right; $0.hang = .alongArm
            }, hold: 0, move: 0.2, label: "Hand travels up close"),
            Keyframe(pose: lbBody(P3(0, 0.925, 0.03), lean: -2, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0)).with {
                $0.handR = P3(-0.20, 1.95, 0.12); $0.elbowDirR = P3(-1, 0.3, -0.3)
                $0.armFwdL = 0; $0.armOutL = 40
                $0.bell = .right; $0.hang = .rack
            }, hold: 0, move: 0.15, label: "Punch up through the handle"),
            Keyframe(pose: lbBody(P3(0, 0.91, 0.02), lean: -2, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0)).with {
                $0.handR = P3(-0.18, 2.12, 0.02); $0.elbowDirR = P3(-1, 0, -0.5)
                $0.armFwdL = 0; $0.armOutL = 40
                $0.bell = .right; $0.hang = .rack
            }, hold: 1.0, move: 0.4, label: "Lock out overhead"),
            Keyframe(pose: lbBody(P3(0, 0.89, 0.03), lean: 4, footL: P3(0.26, 0, 0), footR: P3(-0.26, 0, 0)).with {
                $0.handR = P3(-0.18, 1.70, 0.30); $0.elbowDirR = P3(-1, 0, -0.5)
                $0.armFwdL = 0; $0.armOutL = 40
                $0.bell = .right; $0.hang = .alongArm
            }, hold: 0, move: 0.3, label: "Guide it down in front of your face"),
            Keyframe(pose: lbSwing(.drop, hand: .right, elbow: P3(-0.5, -0.4, -0.6)), hold: 0, move: 0.3, label: "Let it fall"),
        ]),
        startWeight: 1, repRange: 3...6, repStep: 1,
        category: .ballistic, level: .advanced,
        primary: [.glutes, .hamstrings, .frontDelts],
        secondary: [.traps, .upperBack, .triceps, .forearms, .abs, .lowerBack],
        introWeek: 10, perSide: true
    )

    // MARK: Hinges

    static let romanianDeadlift = Exercise(
        id: "romanian_deadlift",
        name: "Kettlebell Romanian deadlift",
        kind: .bell,
        why: "A slow hinge from standing with soft knees. The bell slides down your legs, which loads the hamstrings and glutes and stretches the back of your thighs.",
        setup: [
            "Stand tall, feet hip-width apart, holding the bell in both hands in front of your thighs.",
            "Soften your knees a little and keep that same bend the whole time. Pull your shoulders down away from your ears.",
        ],
        cues: [
            "Push your hips straight back, like closing a car door with your butt.",
            "Keep the bell close, sliding down your thighs and shins. Back flat, neck long, eyes on the floor ahead.",
            "Lower until you feel a strong stretch in the back of your thighs, or until your back can't stay flat. Around mid-shin is plenty.",
            "Squeeze your glutes and drive your hips forward to stand tall. No leaning back at the top.",
        ],
        mistakes: [
            "Rounding your back to reach lower.",
            "Bending your knees into a squat instead of sending your hips back.",
            "Letting the bell drift away from your legs.",
        ],
        safety: [
            "Go only as low as your back stays flat. A stretch in the hamstrings is fine, back pain means stop and lighten the bell.",
            "Set the bell down under control when you finish.",
        ],
        focus: [.hamstrings, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbHold(lbBody(P3(0, 0.92, 0), footL: P3(0.14, 0, 0), footR: P3(-0.14, 0, 0)), P3(0, 0.89, 0.13)),
                     hold: 0.6, move: 1.6, label: "Stand tall, soft knees"),
            Keyframe(pose: lbHold(lbBody(P3(0, 0.86, -0.30), lean: 84, footL: P3(0.14, 0, 0), footR: P3(-0.14, 0, 0)), P3(0, 0.55, 0.12)),
                     hold: 0.6, move: 1.4, label: "Hips back, bell slides down your legs"),
        ]),
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .hinge, level: .beginner,
        primary: [.hamstrings, .glutes],
        secondary: [.lowerBack, .upperBack, .forearms],
        introWeek: 2
    )

    static let sumoDeadlift = Exercise(
        id: "sumo_deadlift",
        name: "Kettlebell sumo deadlift",
        kind: .bell,
        why: "A wide-stance deadlift. The shorter pull and more upright back make it friendly for beginners, and it works glutes and inner thighs.",
        setup: [
            "Stand with feet about twice shoulder-width apart, toes turned out 30 to 45 degrees. Bell on the floor between your feet.",
            "Sit your hips back and down, chest up, and take the handle with both hands, arms straight. Pull your shoulders down away from your ears.",
        ],
        cues: [
            "Big breath and brace your stomach.",
            "Push the floor apart with your feet and stand up. Your knees track over your toes.",
            "Hips and chest rise together, and the bell stays close to your body.",
            "Squeeze your glutes at the top and stand tall. Lower it the same way, knees out, bell straight down.",
        ],
        mistakes: [
            "Knees caving in as you stand.",
            "Hips shooting up first, so the back rounds and the bell stays behind.",
            "Rounding your back to reach the handle.",
        ],
        safety: [
            "If your hips or groin pinch, narrow your stance a little.",
            "Back pain (not muscle tiredness) means stop. Always set the bell down with control.",
        ],
        focus: [.glutes, .quads, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbHold(lbBody(P3(0, 0.87, 0), footL: P3(0.40, 0, 0), footR: P3(-0.40, 0, 0)), P3(0, 0.86, 0.10)),
                     hold: 0.6, move: 1.4, label: "Stand tall, glutes tight"),
            Keyframe(pose: lbHold(lbBody(P3(0, 0.46, -0.22), lean: 65, footL: P3(0.40, 0, 0), footR: P3(-0.40, 0, 0)), P3(0, 0.235, 0.08)),
                     hold: 0.5, move: 1.2, label: "Sit back, chest up, knees out"),
        ]),
        startWeight: 3, repRange: 6...12, repStep: 2,
        category: .hinge, level: .beginner,
        primary: [.glutes, .adductors, .quads],
        secondary: [.hamstrings, .lowerBack, .upperBack, .traps, .forearms],
        introWeek: 2
    )

    static let suitcaseDeadlift = Exercise(
        id: "suitcase_deadlift",
        name: "Single-leg suitcase deadlift",
        kind: .bell,
        why: "A one-legged hinge with the bell at your side. It builds balance, hamstrings and glutes, and the hips that steady you every time you walk.",
        setup: [
            "Hold the bell in your right hand at your side, like a suitcase. You'll stand on your left leg, the side opposite the bell.",
            "Soften the standing knee. Pick a spot on the floor a few feet ahead and keep your eyes on it. Keep a desk or wall within reach of your free hand until you're steady.",
        ],
        cues: [
            "Hinge: your hips go back and your free leg goes back, together like a seesaw.",
            "Keep your hips square to the floor and your back flat. The bell hangs straight down by your standing leg.",
            "Lower until your torso and back leg are nearly level, or as low as you can keep your back flat.",
            "Squeeze the standing-leg glute and drive your hips forward to stand. Touch the floor with your free foot between reps if you wobble.",
        ],
        mistakes: [
            "Opening your hips up toward the ceiling.",
            "Rounding your back to reach lower.",
            "Locking the standing knee straight.",
        ],
        safety: [
            "Use a wall or desk for balance while you learn. If you start to fall, step down and set the bell down. Never drop it.",
            "Lighter is better here: a bell that's too heavy makes you wobble and your back round.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbBody(P3(0.02, 0.92, 0), footL: P3(0.08, 0, 0), footR: P3(-0.08, 0, 0)).with {
                $0.handR = P3(-0.19, 0.88, 0.02)
                $0.armFwdL = 0; $0.armOutL = 50
                $0.bell = .right; $0.hang = .hanging
            }, hold: 0.6, move: 1.0, label: "Stand tall on your left leg"),
            Keyframe(pose: lbBody(P3(0.02, 0.89, -0.09), lean: 40, footL: P3(0.08, 0, 0), footR: P3(-0.08, 0.28, -0.765)).with {
                $0.handR = P3(-0.18, 0.78, 0.20)
                $0.armFwdL = 0; $0.armOutL = 50
                $0.bell = .right; $0.hang = .hanging
            }, hold: 0, move: 0.8, label: "Hips and free leg start back"),
            Keyframe(pose: lbBody(P3(0.02, 0.89, -0.18), lean: 80, footL: P3(0.08, 0, 0), footR: P3(-0.08, 0.86, -1.04)).with {
                $0.handR = P3(-0.17, 0.58, 0.24)
                $0.armFwdL = 0; $0.armOutL = 50
                $0.bell = .right; $0.hang = .hanging
            }, hold: 0.8, move: 0.8, label: "Hips and free leg back, flat back"),
            Keyframe(pose: lbBody(P3(0.02, 0.89, -0.09), lean: 40, footL: P3(0.08, 0, 0), footR: P3(-0.08, 0.28, -0.765)).with {
                $0.handR = P3(-0.18, 0.78, 0.20)
                $0.armFwdL = 0; $0.armOutL = 50
                $0.bell = .right; $0.hang = .hanging
            }, hold: 0, move: 1.0, label: "Squeeze to stand"),
        ]),
        startWeight: 1, repRange: 5...8, repStep: 1,
        category: .hinge, level: .intermediate,
        primary: [.glutes, .hamstrings],
        secondary: [.lowerBack, .hipAbductors, .abs, .obliques, .forearms, .calves],
        introWeek: 5, perSide: true
    )

    static let kbGluteBridge = Exercise(
        id: "kb_glute_bridge",
        name: "Kettlebell glute bridge",
        kind: .bell,
        why: "Lying on your back, you drive your hips up with the bell resting on them. It wakes up the glutes that sitting switches off, without loading your back.",
        setup: [
            "Lie on your back, knees bent, feet flat on the floor about hip-width apart, heels roughly a foot from your butt.",
            "Rest the bell on your hip crease (the front of your hips) and hold it there with both hands, arms straight. Wrap it in a towel if it digs in.",
        ],
        cues: [
            "Breathe out, brace your stomach and press through your heels.",
            "Squeeze your glutes to lift your hips until your body makes a straight line from knees to shoulders.",
            "Ribs down: don't arch your lower back. Pause 1 to 2 seconds at the top with your glutes tight.",
            "Lower slowly until your butt lightly touches the floor, then go again.",
        ],
        mistakes: [
            "Arching your lower back to get higher instead of squeezing your glutes.",
            "Pushing through your toes, so your thighs do the work instead of your glutes.",
            "Letting your knees fall apart or squeeze together.",
        ],
        safety: [
            "Keep a firm hold on the bell so it can't roll off your hips.",
            "If your hamstrings cramp, move your feet a little closer to your butt.",
        ],
        focus: [.glutes, .hamstrings, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbBody(P3(0, 0.13, 0), footL: P3(0.12, 0, 0.40), footR: P3(-0.12, 0, 0.40)).with {
                $0.bodyPitch = -90
                $0.grip(P3(0, 0.38, -0.06))
                $0.bell = .both; $0.hang = .hanging
            }, hold: 0.6, move: 1.3, label: "Lie back, bell on your hips"),
            Keyframe(pose: lbBody(P3(0, 0.40, 0), footL: P3(0.12, 0, 0.40), footR: P3(-0.12, 0, 0.40)).with {
                $0.bodyPitch = -119
                $0.grip(P3(0, 0.50, -0.05))
                $0.bell = .both; $0.hang = .hanging
            }, hold: 1.2, move: 1.2, label: "Squeeze glutes, hips up"),
        ]),
        startWeight: 2, repRange: 10...15, repStep: 1,
        category: .hinge, level: .beginner,
        primary: [.glutes],
        secondary: [.hamstrings, .abs, .lowerBack],
        introWeek: 2
    )

    // MARK: Squats and lunges

    static let rackFrontSquat = Exercise(
        id: "rack_front_squat",
        name: "Rack front squat",
        kind: .bell,
        why: "A squat with the bell resting at your shoulder (the rack). Holding the weight on one side makes your core work to keep you upright.",
        setup: [
            "Get the bell to your right shoulder: elbow tucked on your ribs, fist by your collarbone, the bell resting on the back of your forearm.",
            "Left arm out to the side for balance. Feet shoulder-width apart, toes turned out a little.",
        ],
        cues: [
            "Keep your elbow glued to your ribs so the bell doesn't pull you sideways.",
            "Sit straight down between your heels with your chest tall.",
            "Knees follow your toes. Ribs down, shoulders level.",
            "Push your whole foot into the floor and squeeze your glutes to stand. Swap the bell to the other shoulder after the set.",
        ],
        mistakes: [
            "Leaning away from the bell.",
            "Letting your elbow flare out so the bell slides forward.",
            "Heels lifting off the floor.",
        ],
        safety: [
            "Squat down to a chair at first, just like the goblet squat, and go only as deep as your back stays straight.",
            "Choose a bell light enough that your wrist stays straight in the rack.",
        ],
        focus: [.quads, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbRack(lbBody(P3(0, 0.91, 0), footL: P3(0.19, 0, 0), footR: P3(-0.19, 0, 0))),
                     hold: 0.6, move: 1.6, label: "Stand tall, bell racked"),
            Keyframe(pose: lbRack(lbBody(P3(0, 0.52, -0.20), lean: 22, footL: P3(0.19, 0, 0), footR: P3(-0.19, 0, 0))),
                     hold: 0.5, move: 1.2, label: "Sit between your heels"),
        ]),
        startWeight: 1, repRange: 5...8, repStep: 1,
        category: .squat, level: .intermediate,
        primary: [.quads, .glutes],
        secondary: [.abs, .obliques, .adductors, .upperBack, .frontDelts],
        introWeek: 5, perSide: true
    )

    static let gobletReverseLunge = Exercise(
        id: "goblet_reverse_lunge",
        name: "Goblet reverse lunge",
        kind: .bell,
        why: "Stepping back into a lunge builds single-leg strength and balance, and it is kinder to your knees than stepping forward.",
        setup: [
            "Hold the bell at your chest by the horns, elbows pointing down, like the goblet squat.",
            "Stand tall, feet hip-width apart, with clear floor behind you. Keep a wall or desk within reach if you feel wobbly.",
        ],
        cues: [
            "Step one foot back in a long step and land on the ball of that foot.",
            "Lower your back knee straight down until it hovers just above the floor.",
            "Your front shin stays nearly vertical and your front foot stays flat. Chest tall, bell on your chest.",
            "Push through your front heel to stand and bring the back foot in. Alternate legs, or do all reps on one side.",
        ],
        mistakes: [
            "Taking too short a step, so the front knee shoots way past your toes.",
            "Leaning forward and letting the bell drift away from your chest.",
            "Slamming the back knee onto the floor.",
            "Stepping onto a tightrope: keep both feet hip-width apart.",
        ],
        safety: [
            "Touch a wall or desk with one hand if you wobble. Go only as low as you can control.",
        ],
        focus: [.quads, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.92, 0))), hold: 0.6, move: 0.5, label: "Stand tall"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.84, -0.12), lean: 6, footR: P3(-0.12, 0.16, -0.45))),
                     hold: 0, move: 0.5, label: "Step back"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.58, -0.36), lean: 6, footR: P3(-0.12, 0.14, -0.92))),
                     hold: 0.5, move: 0.6, label: "Back knee straight down"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.84, -0.12), lean: 6, footR: P3(-0.12, 0.16, -0.45))),
                     hold: 0, move: 0.5, label: "Push through your front heel"),
        ]),
        startWeight: 1, repRange: 5...10, repStep: 1,
        category: .squat, level: .beginner,
        primary: [.quads, .glutes],
        secondary: [.hamstrings, .adductors, .hipAbductors, .calves, .abs],
        introWeek: 4, perSide: true
    )

    static let splitSquat = Exercise(
        id: "split_squat",
        name: "Goblet split squat",
        kind: .bell,
        why: "A lunge without the stepping: your feet stay put and you move straight up and down. A calm way to build single-leg strength.",
        setup: [
            "Take a long step forward, feet hip-width apart (not one directly in front of the other) and your back heel off the floor.",
            "Hold the bell at your chest by the horns. Stand tall with most of your weight on the front foot.",
        ],
        cues: [
            "Lower straight down, like an elevator, until your back knee hovers just above the floor.",
            "Front foot flat, front knee over your toes. Torso tall, bell on your chest.",
            "Push through your front foot to stand without letting your feet move.",
            "Do all your reps on one leg, then switch.",
        ],
        mistakes: [
            "Standing with your feet too close, so the front knee runs way past your toes.",
            "Leaning your body forward.",
            "Putting your feet on a tightrope, which makes you wobble.",
        ],
        safety: [
            "Keep a wall or desk within reach for balance. Lower with control and stop if your front knee hurts.",
        ],
        focus: [.quads, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.80, -0.05), lean: 4, footL: P3(0.12, 0, 0.36), footR: P3(-0.12, 0.14, -0.50))),
                     hold: 0.6, move: 1.5, label: "Stand tall in a long stance"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.54, -0.09), lean: 4, footL: P3(0.12, 0, 0.36), footR: P3(-0.12, 0.14, -0.50))),
                     hold: 0.5, move: 1.3, label: "Straight down, back knee hovers"),
        ]),
        startWeight: 1, repRange: 6...10, repStep: 1,
        category: .squat, level: .beginner,
        primary: [.quads, .glutes],
        secondary: [.adductors, .hamstrings, .hipAbductors, .calves, .abs],
        introWeek: 3, perSide: true
    )

    static let cossackLunge = Exercise(
        id: "cossack_lunge",
        name: "Lateral (Cossack) lunge",
        kind: .bell,
        why: "A deep side-to-side lunge that strengthens your legs and opens tight inner thighs and hips, which sitting all day shortens.",
        setup: [
            "Stand with your feet about twice shoulder-width apart, toes turned out a little. Hold the bell at your chest by the horns.",
            "Clear space on both sides, and keep a wall or desk within reach if you need it.",
        ],
        cues: [
            "Shift your hips sideways over your right foot and sit down onto that leg, like sitting back into a chair.",
            "Your bent knee follows your toes. The other leg stays straight, and its toes can lift.",
            "Keep the heel of the bent leg flat and your chest tall.",
            "Go only as deep as you can with your heel down and your back straight.",
            "Push through the whole foot of your bent leg to shift back to the middle, then sit into the other side.",
        ],
        mistakes: [
            "The heel of the bent leg lifting.",
            "Rounding your back and dropping your chest toward the floor.",
            "Letting the bent knee cave inward.",
        ],
        safety: [
            "Start shallow, with a light bell or none, and hold a wall for balance. Sharp pinching in the knee or hip means ease off the depth.",
        ],
        focus: [.quads, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.83, 0), footL: P3(0.48, 0, 0), footR: P3(-0.48, 0, 0))),
                     hold: 0.6, move: 1.4, label: "Wide stance, chest tall"),
            Keyframe(pose: lbGoblet(lbBody(P3(0.36, 0.52, 0), lean: 18, footL: P3(0.48, 0, 0), footR: P3(-0.48, 0, 0))),
                     hold: 0.8, move: 1.6, label: "Sit onto the bent leg, other leg straight"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.83, 0), footL: P3(0.48, 0, 0), footR: P3(-0.48, 0, 0))),
                     hold: 0.3, move: 1.4, label: "Shift back to the middle"),
            Keyframe(pose: lbGoblet(lbBody(P3(-0.36, 0.52, 0), lean: 18, footL: P3(0.48, 0, 0), footR: P3(-0.48, 0, 0))),
                     hold: 0.8, move: 1.6, label: "Sit into the other side"),
        ]),
        startWeight: 1, repRange: 4...8, repStep: 1,
        category: .squat, level: .intermediate,
        primary: [.adductors, .glutes, .quads],
        secondary: [.hamstrings, .hipAbductors, .calves, .abs],
        introWeek: 6, perSide: true
    )

    static let gobletStepUp = Exercise(
        id: "goblet_step_up",
        name: "Goblet step-up",
        kind: .bell,
        why: "Stepping up onto a chair or step trains one leg at a time, which builds quad and glute strength you use on every staircase.",
        setup: [
            "Face a sturdy chair or step, knee height or lower. Push it against a wall so it can't slide.",
            "Hold the bell at your chest by the horns, elbows down. Put one whole foot flat on the step.",
        ],
        cues: [
            "Press through the heel of the foot on the step to stand up. Don't push off the foot on the floor.",
            "Stand tall on the step with your glutes squeezed, other knee lifted a little.",
            "Step down slowly, reaching your free foot back to the floor under control.",
            "Keep the bell on your chest and your torso tall the whole time. Do all reps on one leg, then switch.",
        ],
        mistakes: [
            "Pushing off the floor foot, so the leg on the step barely works.",
            "Using a step that's too high, so you round your back or hike your hip.",
            "Letting the knee on the step cave inward.",
        ],
        safety: [
            "Use a low, steady step while you learn, and keep a hand free to touch a wall if you wobble.",
            "Check that the step is stable, and stay off a chair on wheels.",
        ],
        focus: [.quads, .glutes, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.92, 0))), hold: 0.6, move: 0.8, label: "Stand facing the step"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.92, -0.08), lean: 8, footR: P3(-0.12, 0.30, 0.30))),
                     hold: 0.5, move: 1.0, label: "Foot flat on the step"),
            Keyframe(pose: lbGoblet(lbBody(P3(-0.02, 1.20, 0.30), footL: P3(0.10, 0.40, 0.55), footR: P3(-0.12, 0.30, 0.30))),
                     hold: 0.7, move: 1.0, label: "Drive up, stand tall"),
            Keyframe(pose: lbGoblet(lbBody(P3(0, 0.92, -0.08), lean: 8, footR: P3(-0.12, 0.30, 0.30))),
                     hold: 0, move: 0.9, label: "Step down slowly"),
        ], props: [.step(at: P3(-0.07, 0, 0.32), height: 0.30)]),
        startWeight: 1, repRange: 5...10, repStep: 1,
        category: .squat, level: .beginner,
        primary: [.quads, .glutes],
        secondary: [.hamstrings, .hipAbductors, .calves, .abs],
        introWeek: 3, perSide: true
    )

    static let sumoSquat = Exercise(
        id: "sumo_squat",
        name: "Kettlebell sumo squat",
        kind: .bell,
        why: "A wide squat that works the glutes and inner thighs. The bell hangs between your legs, where it is easy to hold.",
        setup: [
            "Stand with feet about twice shoulder-width apart, toes turned out 30 to 45 degrees.",
            "Hold the bell by the handle in both hands, arms straight, so it hangs between your thighs.",
        ],
        cues: [
            "Chest tall. Push your knees out over your toes as you sit straight down.",
            "Let the bell hang between your knees with your arms relaxed.",
            "Go down until your thighs are about level with the floor, or as low as you can with your heels flat.",
            "Push the floor apart with your feet and squeeze your glutes to stand tall.",
        ],
        mistakes: [
            "Knees caving inward.",
            "Leaning forward and rounding your back.",
            "Heels lifting off the floor.",
        ],
        safety: [
            "If your hips or inner thighs pinch, narrow your stance and go less deep.",
        ],
        focus: [.glutes, .quads, .core],
        motion: Motion(keyframes: [
            Keyframe(pose: lbHold(lbBody(P3(0, 0.88, 0), footL: P3(0.36, 0, 0), footR: P3(-0.36, 0, 0)), P3(0, 0.84, 0.10)),
                     hold: 0.6, move: 1.5, label: "Wide stance, stand tall"),
            Keyframe(pose: lbHold(lbBody(P3(0, 0.50, -0.10), lean: 15, footL: P3(0.36, 0, 0), footR: P3(-0.36, 0, 0)), P3(0, 0.46, 0.12)),
                     hold: 0.5, move: 1.3, label: "Sit down, knees out"),
        ]),
        startWeight: 2, repRange: 8...12, repStep: 2,
        category: .squat, level: .beginner,
        primary: [.quads, .glutes, .adductors],
        secondary: [.hamstrings, .hipAbductors, .abs, .forearms],
        introWeek: 2
    )
}
