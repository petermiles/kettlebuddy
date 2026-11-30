import Foundation

enum BellHold: String {
    case none, left, right, both
}

enum BellHang {
    /// Bell hangs straight down from the hand (deadlift, row, carry, goblet).
    case hanging
    /// Bell extends along the forearm (swing).
    case alongArm
}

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
