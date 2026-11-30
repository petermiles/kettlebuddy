import Foundation

enum BellHold: String {
    case none, left, right, both
}

enum BellHang {
    /// Bell hangs straight down from the hand (deadlift, row, carry, goblet).
    case hanging
    /// Bell extends along the forearm (swing).
    case alongArm
    /// Ball rests on the back of the forearm, outside the wrist (rack, presses, floor press, overhead carry).
    case rack
    /// Ball points straight up above the handle (bottoms-up press).
    case bottomsUp
}

/// A point in the figure's floor frame, in metres: x = toward the figure's left, y = up, z = forward
/// (the way the figure faces). The origin is on the floor, midway between the standing feet.
typealias P3 = SIMD3<Double>

/// Body parts the mannequin can light up while a cue is about them.
enum BodyPart: String, CaseIterable {
    case glutes, hamstrings, quads, calves, core, upperBack, neck, shoulders, arms
}

/// One body position. Angles are degrees.
/// - Legs: `hip` flexes the thigh forward, `knee` bends the shin back. Feet stay planted.
/// - Spine: `lean` tips the torso forward from the hips, `curve` rounds (+) or arches (-) the upper back,
///   `twist` rotates the torso (+ = toward the figure's left).
/// - Arms: `armFwd` is the upper arm's angle from hanging straight down, measured in the world
///   (0 = down, 90 = straight forward, negative = behind the body), whatever the torso does.
///   `armOut` raises it out to the side, `armTwist` rotates it about its long axis, `elbow` bends.
/// - Neck: `neck` nods (+ = chin down), `neckTilt` tilts the ear toward the shoulder (+ = left), `headBack` glides the head back (m).
struct Pose {
    var hipL = 0.0, kneeL = 0.0, hipR = 0.0, kneeR = 0.0
    var lean = 0.0, curve = 0.0, twist = 0.0
    var neck = 0.0, neckTilt = 0.0, headBack = 0.0
    var armFwdL = 0.0, armOutL = 6.0, armTwistL = 0.0, elbowL = 6.0
    var armFwdR = 0.0, armOutR = 6.0, armTwistR = 0.0, elbowR = 6.0
    var bell: BellHold = .none
    var hang: BellHang = .hanging
    /// Half-kneeling: the right knee rests on the floor instead of the feet carrying the body.
    var kneel = false
    /// Spreads both legs out to the side (degrees), for a wider stance.
    var legOut = 4.0
    /// Tips the whole body about the hips (degrees): -90 = lying on your back (face up), +90 = face down
    /// (plank, push-up). With `hipHeight`, the feet are no longer planted; arms stay world-relative.
    var bodyPitch = 0.0
    /// Height of the hips above the floor (m) when not standing on the feet: floor work, bridges, sitting.
    /// nil = stand on the straighter leg (or kneel, with `kneel`).
    var hipHeight: Double?
    /// Rolls the whole body onto its side (degrees, + = onto its right side), e.g. side plank.
    var bodyRoll = 0.0

    // Inverse kinematics. Targets are points in the floor frame (see `P3`); a limb with a target ignores its
    // joint angles above and bends to reach the target, so hands stay on the bell and feet stay on the floor.
    /// Where each hand grips (the bell's handle when that hand holds it).
    var handL: P3?, handR: P3?
    /// Which way each elbow points (floor frame direction). nil = down, out and back.
    var elbowDirL: P3?, elbowDirR: P3?
    /// Pelvis centre. When set, the legs are solved too: the ankles go to `footL`/`footR`
    /// (default: on the floor under the hips, at z = 0) and the knees point along `kneeDir`.
    var pelvisAt: P3?
    /// Floor point under each ankle (the ankle sits `ankleHeight` above it).
    var footL: P3?, footR: P3?
    /// Which way the knees point (floor frame direction). nil = the pelvis's forward, a little outward.
    /// `kneeDirL`/`kneeDirR` override it for one leg.
    var kneeDir: P3?, kneeDirL: P3?, kneeDirR: P3?

    /// Both hands on one handle centred at `p`, `width` apart.
    mutating func grip(_ p: P3, width: Double = 0.09) {
        handL = p + P3(width / 2, 0, 0)
        handR = p - P3(width / 2, 0, 0)
    }

    static let standing = Pose()

    func with(_ change: (inout Pose) -> Void) -> Pose {
        var copy = self
        change(&copy)
        return copy
    }

    /// Sets both legs.
    mutating func legs(hip: Double, knee: Double) {
        hipL = hip; hipR = hip; kneeL = knee; kneeR = knee
    }

    /// Sets both arms to the same position.
    mutating func arms(fwd: Double, out: Double = 6, twist: Double = 0, elbow: Double = 6) {
        armFwdL = fwd; armFwdR = fwd
        armOutL = out; armOutR = out
        armTwistL = twist; armTwistR = twist
        elbowL = elbow; elbowR = elbow
    }

    static func lerp(_ a: Pose, _ b: Pose, _ t: Double) -> Pose {
        func m(_ x: Double, _ y: Double) -> Double { x + (y - x) * t }
        var p = Pose()
        p.hipL = m(a.hipL, b.hipL); p.kneeL = m(a.kneeL, b.kneeL)
        p.hipR = m(a.hipR, b.hipR); p.kneeR = m(a.kneeR, b.kneeR)
        p.lean = m(a.lean, b.lean); p.curve = m(a.curve, b.curve); p.twist = m(a.twist, b.twist)
        p.neck = m(a.neck, b.neck); p.neckTilt = m(a.neckTilt, b.neckTilt); p.headBack = m(a.headBack, b.headBack)
        p.armFwdL = m(a.armFwdL, b.armFwdL); p.armOutL = m(a.armOutL, b.armOutL)
        p.armTwistL = m(a.armTwistL, b.armTwistL); p.elbowL = m(a.elbowL, b.elbowL)
        p.armFwdR = m(a.armFwdR, b.armFwdR); p.armOutR = m(a.armOutR, b.armOutR)
        p.armTwistR = m(a.armTwistR, b.armTwistR); p.elbowR = m(a.elbowR, b.elbowR)
        p.bell = a.bell == .none ? b.bell : a.bell
        p.hang = t < 0.5 ? a.hang : b.hang
        p.kneel = a.kneel
        p.legOut = m(a.legOut, b.legOut)
        p.bodyPitch = m(a.bodyPitch, b.bodyPitch)
        p.bodyRoll = m(a.bodyRoll, b.bodyRoll)
        if let ha = a.hipHeight, let hb = b.hipHeight { p.hipHeight = m(ha, hb) } else { p.hipHeight = t < 0.5 ? a.hipHeight : b.hipHeight }
        func v(_ x: P3?, _ y: P3?) -> P3? {
            if let x, let y { return x + (y - x) * t }
            return t < 0.5 ? x : y
        }
        p.handL = v(a.handL, b.handL); p.handR = v(a.handR, b.handR)
        p.elbowDirL = v(a.elbowDirL, b.elbowDirL); p.elbowDirR = v(a.elbowDirR, b.elbowDirR)
        p.pelvisAt = v(a.pelvisAt, b.pelvisAt)
        p.footL = v(a.footL, b.footL); p.footR = v(a.footR, b.footR)
        p.kneeDir = v(a.kneeDir, b.kneeDir); p.kneeDirL = v(a.kneeDirL, b.kneeDirL); p.kneeDirR = v(a.kneeDirR, b.kneeDirR)
        return p
    }
}

/// Hold `pose` for `hold` seconds, then move to the next keyframe over `move` seconds. The list loops.
struct Keyframe {
    var pose: Pose
    var hold: Double
    var move: Double
    /// Short label shown while this keyframe is the current phase, e.g. "Hips back".
    var label: String
}

struct Motion {
    var keyframes: [Keyframe]
    /// Furniture drawn with the figure, so hands and feet have something to touch.
    var props: [Prop] = []

    var cycle: Double { keyframes.reduce(0) { $0 + $1.hold + $1.move } }

    /// Pose and current phase label at time `t` seconds into the loop.
    func sample(at t: Double) -> (Pose, String) {
        guard let first = keyframes.first else { return (.standing, "") }
        guard keyframes.count > 1 else { return (first.pose, first.label) }
        var time = t.truncatingRemainder(dividingBy: cycle)
        for (i, k) in keyframes.enumerated() {
            if time < k.hold { return (k.pose, k.label) }
            time -= k.hold
            let next = keyframes[(i + 1) % keyframes.count]
            if time < k.move {
                let x = time / k.move
                let eased = x * x * (3 - 2 * x)
                return (Pose.lerp(k.pose, next.pose, eased), next.label)
            }
            time -= k.move
        }
        return (first.pose, first.label)
    }
}

/// Simple furniture in the floor frame (see `P3`), drawn as grey boxes.
enum Prop {
    /// A chair seat 0.45 m high, centred `z` metres in front of (+) or behind (-) the feet, facing the figure.
    case chair(z: Double)
    /// A wall across the room, its face `z` metres in front of (+) or behind (-) the feet.
    case wall(z: Double)
    /// A wall along the figure's side, its face `x` metres to the left (+) or right (-).
    case sideWall(x: Double)
    /// A desk top 0.75 m high whose near edge is `z` in front, centred `x` to the side.
    case desk(x: Double, z: Double)
    /// A step `height` high, centred at `at` on the floor.
    case step(at: P3, height: Double)
}
