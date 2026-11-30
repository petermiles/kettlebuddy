import Foundation
import simd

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

    private static func cfRx(_ a: Double) -> simd_double3x3 {
        let c = cos(a * .pi / 180), s = sin(a * .pi / 180)
        return simd_double3x3(columns: (P3(1, 0, 0), P3(0, c, s), P3(0, -s, c)))
    }

    private static func cfRy(_ a: Double) -> simd_double3x3 {
        let c = cos(a * .pi / 180), s = sin(a * .pi / 180)
        return simd_double3x3(columns: (P3(c, 0, -s), P3(0, 1, 0), P3(s, 0, c)))
    }

    private static func cfRz(_ a: Double) -> simd_double3x3 {
        let c = cos(a * .pi / 180), s = sin(a * .pi / 180)
        return simd_double3x3(columns: (P3(c, s, 0), P3(-s, c, 0), P3(0, 0, 1)))
    }

    /// A point given in the upper spine's own frame (x = figure's left, y = up the spine, z = out of the chest,
    /// origin at the base of the chest), in the floor frame. Follows the rig's spine chain, so hands placed this
    /// way travel with the torso (twist, lean, lying, tilting). Needs `pelvisAt`.
    private static func cfOnTorso(_ p: Pose, _ local: P3) -> P3 {
        let pelvis = p.pelvisAt ?? .zero
        let rp = cfRx(p.bodyPitch) * cfRz(-p.bodyRoll)
        let rl = rp * cfRx(p.lean / 2) * cfRy(p.twist / 2)
        let ru = rl * cfRx(p.lean / 2 + p.curve) * cfRy(p.twist / 2)
        let upper = pelvis + rp * P3(0, 0.08, 0) + rl * P3(0, 0.24, 0)
        return upper + ru * local
    }

    private static func cfShoulder(_ p: Pose, left: Bool) -> P3 {
        cfOnTorso(p, P3(left ? 0.19 : -0.19, 0.27, 0))
    }

    /// A circle of hand positions: angle 0 = in front, 90 = to the figure's left, 180 = behind, 270 = to its right.
    private static func cfRing(_ centre: P3, radius: Double, angle: Double) -> P3 {
        let a = angle * .pi / 180
        return centre + P3(radius * sin(a), 0, radius * cos(a))
    }

    // MARK: Carries

    /// A slow walk: stand, step with the left foot, weight over it, step with the right foot, weight over it.
    /// The legs reach treadmill-style so the figure stays near the origin. `carry` places the hands for a pelvis
    /// position; its last argument is how far the left foot is ahead (+0.17 = left foot forward, -0.17 = right).
    private static func cfCarryMotion(tall: String, carry: @escaping (inout Pose, P3, Double) -> Void) -> Motion {
        func step(left: Double, right: Double, liftL: Double = 0, liftR: Double = 0, y: Double, z: Double) -> Pose {
            let pelvis = P3(0, y, z)
            return Pose.standing.with {
                $0.pelvisAt = pelvis
                $0.footL = P3(0.12, liftL, left)
                $0.footR = P3(-0.12, liftR, right)
                $0.kneeDir = P3(0, 0, 1)
                carry(&$0, pelvis, left)
            }
        }
        return Motion(keyframes: [
            Keyframe(pose: step(left: 0, right: 0, y: 0.92, z: 0), hold: 0.5, move: 0.5, label: tall),
            Keyframe(pose: step(left: 0.17, right: -0.17, y: 0.90, z: 0.02), hold: 0.05, move: 0.5, label: "Small step with the left foot"),
            Keyframe(pose: step(left: 0, right: 0, liftR: 0.1, y: 0.925, z: 0), hold: 0, move: 0.5, label: "Weight over the left foot"),
            Keyframe(pose: step(left: -0.17, right: 0.17, y: 0.90, z: 0.02), hold: 0.05, move: 0.5, label: "Small step with the right foot"),
            Keyframe(pose: step(left: 0, right: 0, liftL: 0.1, y: 0.925, z: 0), hold: 0, move: 0.5, label: "Weight over the right foot"),
        ])
    }

    /// The free hand rests on the hip.
    private static func cfHandOnHip(_ p: inout Pose, _ pelvis: P3) {
        p.handL = pelvis + P3(0.22, 0.06, 0.0)
        p.elbowDirL = P3(1, -0.2, -0.5)
    }

    private static let cfFarmerMotion = cfCarryMotion(tall: "Stand tall, shoulder down") { p, pelvis, stride in
        p.bell = .right
        p.handR = pelvis + P3(-0.29, -0.03, 0)
        p.handL = pelvis + P3(0.26, -0.05, -0.4 * stride)
    }

    private static let cfRackMotion = cfCarryMotion(tall: "Elbow tucked, bell racked, stand tall") { p, pelvis, _ in
        p.bell = .right
        p.hang = .rack
        p.handR = pelvis + P3(-0.12, 0.49, 0.17)
        p.elbowDirR = P3(-0.1, -1, -0.1)
        cfHandOnHip(&p, pelvis)
    }

    private static let cfOverheadMotion = cfCarryMotion(tall: "Arm locked out, ribs down") { p, pelvis, _ in
        p.bell = .right
        p.hang = .rack
        p.handR = pelvis + P3(-0.18, 1.21, 0.02)
        cfHandOnHip(&p, pelvis)
    }

    // MARK: Core

    private static let cfHaloMotion = Motion(keyframes: {
        let labels = [
            "Bell at your chin", "Start around the left", "Past your left ear", "Around the back",
            "Behind your head, ribs down", "Around the back", "Past your right ear", "Come back to your chin",
        ]
        return (0..<8).map { i in
            let at = cfRing(P3(0, 1.74, 0), radius: 0.26, angle: Double(i) * 45)
            let pose = Pose.standing.with {
                $0.legOut = 8
                $0.pelvisAt = P3(0, 0.92, 0)
                $0.grip(at, width: 0.08)
                $0.elbowDirL = P3(0.6, -1, 0)
                $0.elbowDirR = P3(-0.6, -1, 0)
                $0.bell = .both
            }
            return Keyframe(pose: pose, hold: i == 0 ? 0.4 : 0.05, move: 0.6, label: labels[i])
        }
    }())

    private static let cfAroundMotion: Motion = {
        let centre = P3(0, 1.0, 0)
        let restL = P3(0.28, 0.9, 0), restR = P3(-0.28, 0.9, 0)
        func around(_ angle: Double) -> P3 { cfRing(centre, radius: 0.3, angle: angle) }
        /// `holder` carries the bell at `at`; the other hand is at `other`.
        func key(_ bell: BellHold, at: P3, other: P3, _ label: String, hold: Double, move: Double) -> Keyframe {
            let pose = Pose.standing.with {
                $0.legOut = 8
                $0.pelvisAt = P3(0, 0.92, 0)
                $0.bell = bell
                if bell == .right { $0.handR = at; $0.handL = other } else { $0.handL = at; $0.handR = other }
                $0.elbowDirL = P3(0.3, -1, -0.4)
                $0.elbowDirR = P3(-0.3, -1, -0.4)
            }
            return Keyframe(pose: pose, hold: hold, move: move, label: label)
        }
        let backP = around(180), frontP = around(0)
        return Motion(keyframes: [
            key(.right, at: around(270), other: restL, "Bell in your right hand", hold: 0.4, move: 0.5),
            key(.right, at: around(225), other: P3(0.10, 1.0, -0.30), "Carry it behind your back", hold: 0, move: 0.5),
            key(.right, at: backP + P3(-0.02, 0, 0), other: backP + P3(0.02, 0, 0), "Left hand meets it behind you", hold: 0.2, move: 0),
            key(.left, at: backP + P3(0.02, 0, 0), other: backP + P3(-0.02, 0, 0), "Left hand takes it", hold: 0.1, move: 0.5),
            key(.left, at: around(135), other: restR, "Carry it round to your left", hold: 0, move: 0.5),
            key(.left, at: around(90), other: restR, "Bell at your left hip", hold: 0.3, move: 0.5),
            key(.left, at: around(45), other: P3(-0.10, 1.0, 0.30), "Bring it across the front", hold: 0, move: 0.5),
            key(.left, at: frontP + P3(0.02, 0, 0), other: frontP + P3(-0.02, 0, 0), "Right hand meets it in front", hold: 0.2, move: 0),
            key(.right, at: frontP + P3(-0.02, 0, 0), other: frontP + P3(0.02, 0, 0), "Right hand takes it", hold: 0.1, move: 0.5),
            key(.right, at: around(315), other: restL, "Carry it round to your right", hold: 0, move: 0.5),
        ])
    }()

    private static let cfEightMotion: Motion = {
        let waitL = P3(0.08, 0.50, -0.08), waitR = P3(-0.08, 0.50, -0.08)
        let meet = P3(0, 0.48, -0.10)
        func key(_ bell: BellHold, at: P3, other: P3, _ label: String, hold: Double = 0.1, move: Double = 0.55) -> Keyframe {
            let pose = Pose.standing.with {
                $0.pelvisAt = P3(0, 0.74, -0.40)
                $0.lean = 68
                $0.neck = -30
                $0.footL = P3(0.30, 0, 0); $0.footR = P3(-0.30, 0, 0)
                $0.bell = bell
                if bell == .right { $0.handR = at; $0.handL = other } else { $0.handL = at; $0.handR = other }
            }
            return Keyframe(pose: pose, hold: hold, move: move, label: label)
        }
        return Motion(keyframes: [
            key(.right, at: P3(-0.36, 0.52, 0.14), other: waitL, "Bell outside your right leg"),
            key(.right, at: P3(-0.05, 0.55, 0.16), other: waitL, "Swing it between your legs"),
            key(.right, at: meet + P3(-0.02, 0, 0), other: meet + P3(0.02, 0, 0), "Left hand takes it behind your legs", hold: 0.15, move: 0),
            key(.left, at: meet + P3(0.02, 0, 0), other: meet + P3(-0.02, 0, 0), "Left hand has it", hold: 0.05),
            key(.left, at: P3(0.28, 0.48, -0.14), other: waitR, "Circle around your left leg"),
            key(.left, at: P3(0.36, 0.52, 0.14), other: waitR, "Bell outside your left leg"),
            key(.left, at: P3(0.05, 0.55, 0.16), other: waitR, "Pass it between your legs again"),
            key(.left, at: meet + P3(0.02, 0, 0), other: meet + P3(-0.02, 0, 0), "Right hand takes it behind your legs", hold: 0.15, move: 0),
            key(.right, at: meet + P3(-0.02, 0, 0), other: meet + P3(0.02, 0, 0), "Right hand has it", hold: 0.05),
            key(.right, at: P3(-0.28, 0.48, -0.14), other: waitL, "Circle around your right leg"),
        ])
    }()

    /// Seated on the floor, knees up, heels down, leaning back, bell held out from the chest and turned with it.
    private static func cfTwistPose(_ twist: Double) -> Pose {
        var p = Pose.standing
        p.pelvisAt = P3(0, 0.12, -0.05)
        p.footL = P3(0.13, 0, 0.42); p.footR = P3(-0.13, 0, 0.42)
        p.kneeDir = P3(0, 1, 0)
        p.lean = -35
        p.twist = twist
        p.neck = 25
        p.bell = .both
        p.elbowDirL = P3(0.5, -1, 0); p.elbowDirR = P3(-0.5, -1, 0)
        p.handL = cfOnTorso(p, P3(0.045, 0.0, 0.34))
        p.handR = cfOnTorso(p, P3(-0.045, 0.0, 0.34))
        return p
    }

    private static let cfTwistMotion = Motion(keyframes: [
        Keyframe(pose: cfTwistPose(0), hold: 0.5, move: 1.0, label: "Lean back, bell at chest"),
        Keyframe(pose: cfTwistPose(50), hold: 0.6, move: 1.2, label: "Turn to the left"),
        Keyframe(pose: cfTwistPose(-50), hold: 0.6, move: 1.4, label: "Turn to the right"),
    ])

    /// High plank, face down: hands under the shoulders, body in one line down to the toes. The hands are placed
    /// from the shoulders (`cfOnTorso`), `at` gives a hand's spot relative to its shoulder (x out, z along the body).
    private static func cfPlankPose(bell: BellHold, left: P3, right: P3) -> Pose {
        var p = Pose.standing
        p.pelvisAt = P3(0, 0.46, -0.10)
        p.bodyPitch = 74
        p.footL = P3(0.12, 0.155, -0.90); p.footR = P3(-0.12, 0.155, -0.90)
        p.bell = bell
        p.handL = left
        p.handR = right
        return p
    }

    private static let cfPlankMotion: Motion = {
        let base = cfPlankPose(bell: .none, left: .zero, right: .zero)
        let shZ = cfShoulder(base, left: true).z
        let rest = shZ + 0.02
        let pL = P3(0.21, 0.10, rest), pR = P3(-0.21, 0.10, rest)
        let supL = P3(0.23, 0.05, shZ), supR = P3(-0.23, 0.05, shZ)
        func key(_ bell: BellHold, left: P3, right: P3, _ label: String, hold: Double, move: Double) -> Keyframe {
            Keyframe(pose: cfPlankPose(bell: bell, left: left, right: right), hold: hold, move: move, label: label)
        }
        return Motion(keyframes: [
            key(.left, left: pL, right: supR, "Plank, bell by your left hand", hold: 0.6, move: 1.0),
            key(.right, left: supL + P3(0, 0, 0.04), right: pL + P3(-0.04, 0, 0), "Right hand reaches under, takes the bell", hold: 0.4, move: 1.2),
            key(.right, left: supL, right: pR, "Drag it across, hips still", hold: 0.6, move: 1.0),
            key(.left, left: pR + P3(0.04, 0, 0), right: supR + P3(0, 0, 0.04), "Left hand reaches under, takes the bell", hold: 0.4, move: 1.2),
        ])
    }()

    /// Lying on your back, arms straight up holding the bell; `foot` is the floor point under each ankle.
    private static func cfDeadBugPose(left: P3, right: P3) -> Pose {
        var p = Pose.standing
        p.pelvisAt = P3(0, 0.14, -0.10)
        p.bodyPitch = -90
        p.footL = left; p.footR = right
        p.kneeDir = P3(0, 1, 0)
        p.bell = .both
        let centre = (cfShoulder(p, left: true) + cfShoulder(p, left: false)) / 2 + P3(0, 0.62, 0.02)
        p.grip(centre, width: 0.09)
        return p
    }

    private static let cfDeadBugMotion: Motion = {
        // Tabletop: knees over hips, shins level. Extended: leg straight, heel hovering above the floor.
        let up = (l: P3(0.10, 0.51, 0.33), r: P3(-0.10, 0.51, 0.33))
        let out = (l: P3(0.10, 0.17, 0.75), r: P3(-0.10, 0.17, 0.75))
        return Motion(keyframes: [
            Keyframe(pose: cfDeadBugPose(left: up.l, right: up.r), hold: 0.6, move: 1.0, label: "Knees over hips, bell up"),
            Keyframe(pose: cfDeadBugPose(left: up.l, right: out.r), hold: 0.6, move: 1.6, label: "Right leg lowers, back flat"),
            Keyframe(pose: cfDeadBugPose(left: up.l, right: up.r), hold: 0.6, move: 1.6, label: "Knees over hips again"),
            Keyframe(pose: cfDeadBugPose(left: out.l, right: up.r), hold: 0.6, move: 1.6, label: "Left leg lowers, back flat"),
        ])
    }()

    // MARK: Full body

    /// One point of the Turkish get-up with the bell in the left hand. The left arm stays straight up from the
    /// shoulder, the eyes on the bell; `post` places the right hand from the right shoulder (nil: free arm).
    private static func cfGetUpPose(pelvis: P3, pitch: Double, neck: Double, footL: P3, footR: P3,
                                    kneeDir: P3 = P3(0, 1, 0), post: P3?, elbowDir: P3? = nil) -> Pose {
        var p = Pose.standing
        p.pelvisAt = pelvis
        p.bodyPitch = pitch
        p.neck = neck
        p.footL = footL; p.footR = footR
        p.kneeDir = kneeDir
        p.bell = .left
        p.hang = .rack
        p.handL = cfShoulder(p, left: true) + P3(0, 0.63, 0)
        p.handR = post
        p.elbowDirR = elbowDir
        return p
    }

    private static let cfGetUpFootL = P3(0.14, 0, 0)

    private static let cfGetUpPoses: [Pose] = {
        func shoulderR(_ pelvis: P3, _ pitch: Double) -> P3 {
            cfShoulder(Pose.standing.with { $0.pelvisAt = pelvis; $0.bodyPitch = pitch }, left: false)
        }
        let lieP = P3(0, 0.13, -0.45)
        let lie = cfGetUpPose(pelvis: lieP, pitch: -90, neck: 0, footL: cfGetUpFootL, footR: P3(-0.58, 0, 0.25),
                              post: { let s = shoulderR(lieP, -90); return P3(s.x - 0.45, 0.05, s.z + 0.42) }())
        let elbow = cfGetUpPose(pelvis: lieP, pitch: -50, neck: -25, footL: cfGetUpFootL, footR: P3(-0.58, 0, 0.25),
                                post: { let s = shoulderR(lieP, -50); return P3(s.x - 0.20, 0.05, s.z + 0.15) }(),
                                elbowDir: P3(0, -1, 0))
        let postP = P3(0, 0.13, -0.40)
        let post = cfGetUpPose(pelvis: postP, pitch: -30, neck: -35, footL: cfGetUpFootL, footR: P3(-0.58, 0, 0.25),
                               post: { let s = shoulderR(postP, -30); return P3(s.x - 0.16, 0.05, s.z + 0.10) }())
        let bridgeP = P3(0, 0.33, -0.18)
        let bridge = cfGetUpPose(pelvis: bridgeP, pitch: -62, neck: -20, footL: cfGetUpFootL, footR: P3(-0.20, 0, 0.50),
                                 post: P3(-0.34, 0.05, -0.58))
        // Hips right down, the right leg sweeping through under the body.
        let sweep = cfGetUpPose(pelvis: P3(0, 0.12, -0.32), pitch: -10, neck: -35, footL: cfGetUpFootL, footR: P3(-0.14, 0.05, -0.55),
                                kneeDir: P3(0, 1, 0.2), post: P3(-0.31, 0.06, -0.42))
        // Right leg trailing straight back, chest turning over the posted hand.
        let rise = cfGetUpPose(pelvis: P3(0, 0.12, -0.36), pitch: 25, neck: -45, footL: cfGetUpFootL, footR: P3(-0.14, 0, -1.22),
                               post: P3(-0.31, 0.06, -0.10))
        let tripod = cfGetUpPose(pelvis: P3(0, 0.26, -0.38), pitch: 62, neck: -55, footL: cfGetUpFootL, footR: P3(-0.14, 0, -1.18),
                                 kneeDir: P3(0, -0.3, 1), post: P3(-0.34, 0.05, 0.12))
        let kneel = cfGetUpPose(pelvis: P3(0, 0.55, -0.22), pitch: 0, neck: -45, footL: cfGetUpFootL, footR: P3(-0.14, 0, -0.66),
                                kneeDir: P3(0, -0.3, 1), post: P3(-0.30, 0.80, -0.05))
        let stand = cfGetUpPose(pelvis: P3(0, 0.92, 0), pitch: 0, neck: -45, footL: P3(0.12, 0, 0), footR: P3(-0.12, 0, 0),
                                kneeDir: P3(0, 0, 1), post: P3(-0.28, 0.86, 0))
        return [lie, elbow, post, bridge, sweep, rise, tripod, kneel, stand]
    }()

    // MARK: Windmill

    private static func cfWindmillPose(pelvis: P3, roll: Double, lean: Double, twist: Double, hand: P3) -> Pose {
        var p = Pose.standing
        p.pelvisAt = pelvis
        p.bodyRoll = roll
        p.lean = lean
        p.twist = twist
        p.neck = -35
        p.footL = P3(0.30, 0, 0); p.footR = P3(-0.30, 0, 0)
        p.kneeDir = P3(0, 0, 1)
        p.bell = .left
        p.hang = .rack
        p.handL = cfShoulder(p, left: true) + P3(0, 0.63, 0)
        p.handR = hand
        return p
    }

    private static let cfWindmillStand = cfWindmillPose(pelvis: P3(0, 0.90, 0), roll: 0, lean: 0, twist: 0, hand: P3(-0.22, 0.96, 0.03))
    private static let cfWindmillBend = cfWindmillPose(pelvis: P3(0.16, 0.80, -0.10), roll: -70, lean: 35, twist: 25, hand: P3(-0.26, 0.30, 0.12))

    // MARK: Thruster

    /// Goblet squat to press: the bell is held at the chest (in the torso's frame) or overhead.
    private static func cfThrusterPose(pelvis: P3, lean: Double, pressed: Bool) -> Pose {
        var p = Pose.standing
        p.legOut = 12
        p.pelvisAt = pelvis
        p.lean = lean
        p.bell = .both
        p.elbowDirL = P3(0.4, -1, 0); p.elbowDirR = P3(-0.4, -1, 0)
        if pressed {
            let top = (cfShoulder(p, left: true) + cfShoulder(p, left: false)) / 2 + P3(0, 0.60, 0.04)
            p.grip(top, width: 0.12)
            p.elbowDirL = P3(1, 0, 0); p.elbowDirR = P3(-1, 0, 0)
        } else {
            p.handL = cfOnTorso(p, P3(0.045, 0.20, 0.22))
            p.handR = cfOnTorso(p, P3(-0.045, 0.20, 0.22))
        }
        return p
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
        motion: cfFarmerMotion,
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
        motion: cfRackMotion,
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
        motion: cfOverheadMotion,
        startWeight: 1, repRange: 15...30, repStep: 5,
        category: .carry, level: .intermediate,
        primary: [.frontDelts, .traps, .obliques],
        secondary: [.triceps, .abs, .upperBack, .forearms],
        introWeek: 6, perSide: true, timed: true
    )

    // MARK: Core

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
        motion: cfHaloMotion,
        startWeight: 1, repRange: 6...10, repStep: 2,
        category: .core, level: .beginner,
        primary: [.frontDelts, .rearDelts, .traps],
        secondary: [.upperBack, .triceps, .abs],
        introWeek: 3
    )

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
        motion: cfAroundMotion,
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .core, level: .beginner,
        primary: [.abs, .obliques],
        secondary: [.forearms, .frontDelts, .rearDelts, .glutes],
        introWeek: 2
    )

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
        motion: cfEightMotion,
        startWeight: 2, repRange: 6...12, repStep: 2,
        category: .core, level: .beginner,
        primary: [.glutes, .hamstrings, .obliques],
        secondary: [.abs, .lowerBack, .forearms, .quads],
        introWeek: 4
    )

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
        motion: cfTwistMotion,
        startWeight: 1, repRange: 10...20, repStep: 2,
        category: .core, level: .beginner,
        primary: [.obliques, .abs],
        secondary: [.lowerBack, .forearms],
        introWeek: 4
    )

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
        motion: cfPlankMotion,
        startWeight: 1, repRange: 6...12, repStep: 2,
        category: .core, level: .intermediate,
        primary: [.abs, .obliques],
        secondary: [.frontDelts, .chest, .triceps, .glutes, .quads, .upperBack],
        introWeek: 6
    )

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
        motion: cfDeadBugMotion,
        startWeight: 0, repRange: 6...12, repStep: 2,
        category: .core, level: .beginner,
        primary: [.abs],
        secondary: [.obliques, .frontDelts, .triceps],
        introWeek: 3
    )

    // MARK: Full body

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
            Keyframe(pose: cfGetUpPoses[0], hold: 0.9, move: 1.4, label: "Lie back, bell pressed straight up"),
            Keyframe(pose: cfGetUpPoses[1], hold: 0.7, move: 1.4, label: "Roll up onto your right elbow"),
            Keyframe(pose: cfGetUpPoses[2], hold: 0.7, move: 1.4, label: "Post up onto your straight right hand"),
            Keyframe(pose: cfGetUpPoses[3], hold: 0.7, move: 1.4, label: "Lift your hips high"),
            Keyframe(pose: cfGetUpPoses[4], hold: 0.3, move: 1.2, label: "Sweep your right leg back and under"),
            Keyframe(pose: cfGetUpPoses[5], hold: 0.2, move: 1.2, label: "Turn your chest over your hand"),
            Keyframe(pose: cfGetUpPoses[6], hold: 0.7, move: 1.4, label: "Knee, foot and hand on the floor"),
            Keyframe(pose: cfGetUpPoses[7], hold: 0.7, move: 1.4, label: "Lift your chest into half-kneeling"),
            Keyframe(pose: cfGetUpPoses[8], hold: 1.0, move: 1.4, label: "Stand tall, bell locked out"),
            Keyframe(pose: cfGetUpPoses[7], hold: 0.4, move: 1.4, label: "Reverse: step back to half-kneeling"),
            Keyframe(pose: cfGetUpPoses[6], hold: 0.4, move: 1.4, label: "Reverse: hand to the floor"),
            Keyframe(pose: cfGetUpPoses[5], hold: 0.2, move: 1.2, label: "Reverse: hips low, leg back"),
            Keyframe(pose: cfGetUpPoses[4], hold: 0.3, move: 1.2, label: "Reverse: sweep the leg back out"),
            Keyframe(pose: cfGetUpPoses[3], hold: 0.4, move: 1.4, label: "Reverse: hips up"),
            Keyframe(pose: cfGetUpPoses[2], hold: 0.4, move: 1.4, label: "Reverse: lower your hips"),
            Keyframe(pose: cfGetUpPoses[1], hold: 0.4, move: 1.4, label: "Reverse: down to the elbow"),
        ]),
        startWeight: 0, repRange: 1...3, repStep: 1,
        category: .fullBody, level: .advanced,
        primary: [.abs, .obliques, .frontDelts, .glutes, .quads],
        secondary: [.triceps, .upperBack, .traps, .hamstrings, .forearms, .chest],
        introWeek: 9, perSide: true
    )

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
            Keyframe(pose: cfThrusterPose(pelvis: P3(0, 0.50, -0.22), lean: 28, pressed: false), hold: 0.4, move: 1.3, label: "Squat down, chest up"),
            Keyframe(pose: cfThrusterPose(pelvis: P3(0, 0.92, 0), lean: 0, pressed: false), hold: 0.3, move: 0.9, label: "Drive up through your feet"),
            Keyframe(pose: cfThrusterPose(pelvis: P3(0, 0.92, 0), lean: 0, pressed: true), hold: 0.6, move: 0.9, label: "Press the bell overhead"),
            Keyframe(pose: cfThrusterPose(pelvis: P3(0, 0.92, 0), lean: 0, pressed: false), hold: 0.3, move: 1.0, label: "Lower the bell to your chest"),
        ]),
        startWeight: 1, repRange: 5...10, repStep: 1,
        category: .fullBody, level: .intermediate,
        primary: [.quads, .glutes, .frontDelts],
        secondary: [.triceps, .abs, .hamstrings, .traps, .upperBack],
        introWeek: 6
    )
}
