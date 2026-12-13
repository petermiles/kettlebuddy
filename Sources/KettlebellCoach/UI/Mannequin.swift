import SceneKit
import SwiftUI

private func rad(_ deg: Double) -> CGFloat { CGFloat(deg * .pi / 180) }

/// A wooden-mannequin figure built from capsules and spheres. Faces +z, y is up.
/// Its left side is +x (s = +1), its right side is -x (s = -1).
final class MannequinRig {
    static let thigh: CGFloat = 0.44, shin: CGFloat = 0.43, ankleHeight: CGFloat = 0.07
    static let upperArm: CGFloat = 0.32, forearm: CGFloat = 0.34
    static let hipOffset: CGFloat = 0.1, shoulderOffset: CGFloat = 0.19

    let root = SCNNode()
    private let pelvis = SCNNode()
    private let spineLower = SCNNode(), spineUpper = SCNNode(), neck = SCNNode(), head = SCNNode()
    private var hip: [SCNNode] = [], knee: [SCNNode] = [], ankle: [SCNNode] = []
    private var shoulder: [SCNNode] = [], armTwist: [SCNNode] = [], elbow: [SCNNode] = [], hand: [SCNNode] = []
    private let bell = SCNNode()
    private var bodyParts: [BodyPart: [SCNMaterial]] = [:]
    /// IK targets the last `apply` couldn't reach ("left hand short by 0.12 m"), for the `--render` tool.
    private(set) var misses: [String] = []

    /// Shoulder and hip joint positions (floor frame, metres), to help place IK targets within reach.
    var jointReport: String {
        func f(_ n: SCNNode) -> String {
            let v = n.simdWorldPosition
            return String(format: "(%.2f, %.2f, %.2f)", v.x, v.y, v.z)
        }
        return "shoulders L\(f(shoulder[0])) R\(f(shoulder[1])), hips L\(f(hip[0])) R\(f(hip[1]))"
    }

    private let wood: SCNMaterial = {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = NSColor(red: 0.85, green: 0.68, blue: 0.48, alpha: 1)
        m.roughness.contents = 0.55
        return m
    }()

    private let jointMaterial: SCNMaterial = {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = NSColor(red: 0.55, green: 0.4, blue: 0.27, alpha: 1)
        m.roughness.contents = 0.5
        return m
    }()

    init() {
        root.addChildNode(pelvis)
        part(pelvis, SCNCapsule(capRadius: 0.11, height: 0.32), y: 0.02, rotateZ: true, parts: [.glutes])

        // Legs: index 0 = left (+x), 1 = right (-x).
        for s in [1.0, -1.0] {
            let h = SCNNode(); h.position = SCNVector3(CGFloat(s) * Self.hipOffset, 0, 0)
            pelvis.addChildNode(h)
            joint(h, 0.075)
            part(h, SCNCapsule(capRadius: 0.07, height: Self.thigh + 0.06), y: -Self.thigh / 2, parts: [.quads, .hamstrings])
            let k = SCNNode(); k.position = SCNVector3(0, -Self.thigh, 0)
            h.addChildNode(k)
            joint(k, 0.06)
            part(k, SCNCapsule(capRadius: 0.055, height: Self.shin + 0.04), y: -Self.shin / 2, parts: [.calves])
            let a = SCNNode(); a.position = SCNVector3(0, -Self.shin, 0)
            k.addChildNode(a)
            let foot = SCNNode(geometry: SCNBox(width: 0.09, height: 0.06, length: 0.24, chamferRadius: 0.03))
            foot.geometry?.firstMaterial = jointMaterial
            foot.position = SCNVector3(0, -0.035, 0.06)
            a.addChildNode(foot)
            hip.append(h); knee.append(k); ankle.append(a)
        }

        // Spine, neck and head.
        spineLower.position = SCNVector3(0, 0.08, 0)
        pelvis.addChildNode(spineLower)
        part(spineLower, SCNCapsule(capRadius: 0.12, height: 0.3), y: 0.12, parts: [.core])
        spineUpper.position = SCNVector3(0, 0.24, 0)
        spineLower.addChildNode(spineUpper)
        part(spineUpper, SCNCapsule(capRadius: 0.15, height: 0.34), y: 0.15, parts: [.upperBack])
        part(spineUpper, SCNCapsule(capRadius: 0.07, height: 0.44), y: 0.27, rotateZ: true, parts: [.shoulders])
        neck.position = SCNVector3(0, 0.32, 0)
        spineUpper.addChildNode(neck)
        part(neck, SCNCapsule(capRadius: 0.045, height: 0.14), y: 0.05, parts: [.neck])
        head.position = SCNVector3(0, 0.17, 0)
        neck.addChildNode(head)
        let skull = SCNNode(geometry: SCNSphere(radius: 0.1))
        skull.geometry?.firstMaterial = wood
        skull.scale = SCNVector3(0.95, 1.12, 1)
        head.addChildNode(skull)
        let nose = SCNNode(geometry: SCNSphere(radius: 0.022))
        nose.geometry?.firstMaterial = jointMaterial
        nose.position = SCNVector3(0, 0, 0.1)
        head.addChildNode(nose)

        // Arms.
        for s in [1.0, -1.0] {
            let sh = SCNNode(); sh.position = SCNVector3(CGFloat(s) * Self.shoulderOffset, 0.27, 0)
            spineUpper.addChildNode(sh)
            joint(sh, 0.06)
            let tw = SCNNode()
            sh.addChildNode(tw)
            part(tw, SCNCapsule(capRadius: 0.05, height: Self.upperArm + 0.04), y: -Self.upperArm / 2, parts: [.arms])
            let e = SCNNode(); e.position = SCNVector3(0, -Self.upperArm, 0)
            tw.addChildNode(e)
            joint(e, 0.045)
            part(e, SCNCapsule(capRadius: 0.04, height: Self.forearm + 0.02), y: -Self.forearm / 2, parts: [.arms])
            let hd = SCNNode(); hd.position = SCNVector3(0, -Self.forearm, 0)
            e.addChildNode(hd)
            joint(hd, 0.05)
            shoulder.append(sh); armTwist.append(tw); elbow.append(e); hand.append(hd)
        }

        // Kettlebell: ball below a handle, -y is "down" from the handle.
        let iron = SCNMaterial()
        iron.lightingModel = .physicallyBased
        iron.diffuse.contents = NSColor(white: 0.08, alpha: 1)
        iron.metalness.contents = 0.6
        iron.roughness.contents = 0.35
        let red = SCNMaterial()
        red.diffuse.contents = NSColor(red: 0.85, green: 0.1, blue: 0.1, alpha: 1)
        let ball = SCNNode(geometry: SCNSphere(radius: 0.095))
        ball.geometry?.firstMaterial = iron
        ball.position = SCNVector3(0, -0.13, 0)
        bell.addChildNode(ball)
        let handle = SCNNode(geometry: SCNTorus(ringRadius: 0.065, pipeRadius: 0.014))
        handle.geometry?.firstMaterial = iron
        handle.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
        handle.position = SCNVector3(0, -0.03, 0)
        bell.addChildNode(handle)
        let dial = SCNNode(geometry: SCNCylinder(radius: 0.05, height: 0.012))
        dial.geometry?.firstMaterial = red
        dial.position = SCNVector3(0, -0.04, 0)
        bell.addChildNode(dial)
        root.addChildNode(bell)

        apply(.standing)
    }

    private func joint(_ parent: SCNNode, _ r: CGFloat) {
        let n = SCNNode(geometry: SCNSphere(radius: r))
        n.geometry?.firstMaterial = jointMaterial
        parent.addChildNode(n)
    }

    private func part(_ parent: SCNNode, _ geometry: SCNGeometry, y: CGFloat, rotateZ: Bool = false, parts: [BodyPart]) {
        let m = wood.copy() as! SCNMaterial
        geometry.firstMaterial = m
        let n = SCNNode(geometry: geometry)
        n.position = SCNVector3(0, y, 0)
        if rotateZ { n.eulerAngles = SCNVector3(0, 0, CGFloat.pi / 2) }
        parent.addChildNode(n)
        for p in parts { bodyParts[p, default: []].append(m) }
    }

    /// Glows the body parts the current exercise is about.
    func highlight(_ parts: [BodyPart], pulse: Double) {
        let glow = NSColor(red: 1, green: 0.45, blue: 0.1, alpha: 1).withAlphaComponent(CGFloat(0.25 + 0.35 * pulse))
        for (part, materials) in bodyParts {
            for m in materials {
                m.emission.contents = parts.contains(part) ? glow : NSColor.black
            }
        }
    }

    func apply(_ p: Pose) {
        misses = []
        // Whole-body tilt (floor work): rotate the pelvis, which carries legs and spine.
        pelvis.eulerAngles = SCNVector3(rad(p.bodyPitch), 0, -rad(p.bodyRoll))

        if let at = p.pelvisAt {
            pelvis.position = SCNVector3(at.x, at.y, at.z)
            solveLegs(p)
        } else {
            // Legs from joint angles: index 0 = left, 1 = right.
            let legs = [(p.hipL, p.kneeL), (p.hipR, p.kneeR)]
            var reach: [(down: CGFloat, fwd: CGFloat)] = []
            for (i, (h, k)) in legs.enumerated() {
                let s: Double = i == 0 ? 1 : -1
                hip[i].eulerAngles = SCNVector3(-rad(h), 0, rad(s * p.legOut))
                knee[i].eulerAngles = SCNVector3(rad(k), 0, 0)
                // Keep the foot flat on the floor, also when the whole body is tipped (bridges, lying moves).
                ankle[i].eulerAngles = SCNVector3(rad(h - k - p.bodyPitch), 0, 0)
                let down = Self.thigh * cos(rad(h)) + Self.shin * cos(rad(h - k))
                let fwd = Self.thigh * sin(rad(h)) + Self.shin * sin(rad(h - k))
                reach.append((down, fwd))
            }
            if let height = p.hipHeight {
                pelvis.position = SCNVector3(0, CGFloat(height), 0)
            } else if p.kneel {
                // Right knee on the floor: the right thigh holds the pelvis up.
                let h = rad(p.hipR)
                pelvis.position = SCNVector3(0, Self.thigh * cos(h) + 0.06, -Self.thigh * sin(h) - 0.25)
            } else {
                // The straighter leg is the standing leg: keep its foot planted at the origin.
                let stance = reach[0].down >= reach[1].down ? reach[0] : reach[1]
                pelvis.position = SCNVector3(0, stance.down + Self.ankleHeight, -stance.fwd)
            }
        }

        // Spine: half the lean at each segment, curve adds to the upper back.
        spineLower.eulerAngles = SCNVector3(rad(p.lean / 2), rad(p.twist / 2), 0)
        spineUpper.eulerAngles = SCNVector3(rad(p.lean / 2 + p.curve), rad(p.twist / 2), 0)
        neck.eulerAngles = SCNVector3(rad(p.neck), 0, -rad(p.neckTilt))
        head.position = SCNVector3(0, 0.17, -CGFloat(p.headBack))

        // Arms: armFwd is in world terms, so add back the torso's pitch. A hand target overrides the angles.
        let torsoPitch = p.lean + p.curve + p.bodyPitch
        let arms = [(p.armFwdL, p.armOutL, p.armTwistL, p.elbowL), (p.armFwdR, p.armOutR, p.armTwistR, p.elbowR)]
        let targets = [(p.handL, p.elbowDirL), (p.handR, p.elbowDirR)]
        for (i, (fwd, out, tw, el)) in arms.enumerated() {
            let s: Float = i == 0 ? 1 : -1
            if let target = targets[i].0 {
                let pole = targets[i].1.map(Self.f3) ?? simd_float3(0.5 * s, -0.6, -0.6)
                solveLimb(root: shoulder[i], twist: armTwist[i], joint: elbow[i], a: Float(Self.upperArm), b: Float(Self.forearm),
                          target: Self.f3(target), pole: pole, bendSign: 1, name: i == 0 ? "left hand" : "right hand")
                continue
            }
            shoulder[i].eulerAngles = SCNVector3(-rad(fwd + torsoPitch), 0, rad(Double(s) * out))
            armTwist[i].eulerAngles = SCNVector3(0, rad(Double(s) * tw), 0)
            elbow[i].eulerAngles = SCNVector3(-rad(el), 0, 0)
        }

        placeBell(p)
    }

    private static func f3(_ v: P3) -> simd_float3 { simd_float3(Float(v.x), Float(v.y), Float(v.z)) }

    /// Legs by inverse kinematics: ankles to the foot targets, knees toward `kneeDir`, feet flat.
    private func solveLegs(_ p: Pose) {
        let forward = pelvis.simdWorldOrientation.act(simd_float3(0, 0, 1))
        let width = Double(Self.hipOffset) + 0.9 * sin(p.legOut * .pi / 180)
        let feet = [p.footL ?? P3(width, 0, 0), p.footR ?? P3(-width, 0, 0)]
        for i in 0..<2 {
            let s: Float = i == 0 ? 1 : -1
            let own = i == 0 ? p.kneeDirL : p.kneeDirR
            let pole = (own ?? p.kneeDir).map(Self.f3) ?? simd_normalize(forward + simd_float3(0.25 * s, 0, 0))
            let ankleAt = Self.f3(feet[i]) + simd_float3(0, Float(Self.ankleHeight), 0)
            solveLimb(root: hip[i], twist: nil, joint: knee[i], a: Float(Self.thigh), b: Float(Self.shin),
                      target: ankleAt, pole: pole, bendSign: -1, name: i == 0 ? "left foot" : "right foot")
            // Feet on the floor lie flat, except behind a kneeling knee (knee on the floor): laces down, toes
            // pointing away from the knee. Feet in the air (lying moves) sit square to the shin, toes along `forward`.
            let kneeAt = knee[i].simdWorldPosition
            if ankleAt.y < 0.2 && kneeAt.y < 0.16 {
                let top = simd_float3(0, -1, 0)
                let toes = Self.perpendicular(ankle[i].simdWorldPosition - kneeAt, to: top)
                ankle[i].simdWorldOrientation = simd_quatf(simd_float3x3(columns: (simd_cross(top, toes), top, toes)))
            } else if ankleAt.y < 0.2 {
                ankle[i].simdWorldOrientation = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
            } else {
                let up = simd_normalize(kneeAt - ankle[i].simdWorldPosition)
                let toes = Self.perpendicular(forward, to: up)
                ankle[i].simdWorldOrientation = simd_quatf(simd_float3x3(columns: (simd_cross(up, toes), up, toes)))
            }
        }
    }

    /// Two-bone IK. Both bones hang along the node's -y. The `joint` node bends about its x axis: an elbow
    /// (`bendSign` +1) folds the lower bone toward +z, a knee (-1) toward -z. The middle joint goes toward `pole`.
    private func solveLimb(root: SCNNode, twist: SCNNode?, joint: SCNNode, a: Float, b: Float,
                           target: simd_float3, pole: simd_float3, bendSign: Float, name: String) {
        let start = root.simdWorldPosition
        var axis = target - start
        if simd_length(axis) < 1e-4 { axis = simd_float3(0, -1e-4, 0) }
        let dir = simd_normalize(axis)
        let d = min(max(simd_length(axis), abs(a - b) + 0.01), a + b - 0.0005)
        let x = (a * a - b * b + d * d) / (2 * d)
        let h = sqrt(max(a * a - x * x, 0))
        let bend = Self.perpendicular(pole, to: dir)
        let mid = start + dir * x + bend * h
        let end = start + dir * d
        let miss = simd_length(target - end)
        if miss > 0.02 { misses.append(String(format: "%@ short by %.2f m", name, miss)) }
        let upper = simd_normalize(mid - start)
        let lower = simd_normalize(end - mid)
        // Frame: -y along the upper bone, the bend direction on ±z.
        let y = -upper
        let z = Self.perpendicular(lower, to: upper, fallback: bend) * bendSign
        let xAxis = simd_cross(y, z)
        twist?.simdOrientation = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1)
        root.simdWorldOrientation = simd_quatf(simd_float3x3(columns: (xAxis, y, z)))
        let angle = acos(simd_clamp(simd_dot(upper, lower), -1, 1))
        joint.simdOrientation = simd_quatf(angle: -angle * bendSign, axis: simd_float3(1, 0, 0))
    }

    /// Unit part of `v` at right angles to unit vector `n`; `fallback` (or any perpendicular) when `v` is parallel to `n`.
    private static func perpendicular(_ v: simd_float3, to n: simd_float3, fallback: simd_float3? = nil) -> simd_float3 {
        let p = v - n * simd_dot(v, n)
        if simd_length(p) > 1e-4 { return simd_normalize(p) }
        if let fallback { return perpendicular(fallback, to: n) }
        let other = abs(n.z) < 0.9 ? simd_float3(0, 0, 1) : simd_float3(1, 0, 0)
        return simd_normalize(simd_cross(n, simd_cross(other, n)))
    }

    private func placeBell(_ p: Pose) {
        let hands: [Int]
        switch p.bell {
        case .none: bell.isHidden = true; return
        case .left: hands = [0]
        case .right: hands = [1]
        case .both: hands = [0, 1]
        }
        bell.isHidden = false
        let grip = hands.map { simd_float3(hand[$0].worldPosition) }.reduce(.zero, +) / Float(hands.count)
        let elbowPos = hands.map { simd_float3(elbow[$0].worldPosition) }.reduce(.zero, +) / Float(hands.count)
        let outward = simd_float3(hands == [0] ? 1 : hands == [1] ? -1 : 0, 0, 0)
        let down: simd_float3
        switch p.hang {
        case .hanging: down = simd_float3(0, -1, 0)
        case .alongArm: down = simd_normalize(grip - elbowPos)
        case .rack: down = simd_normalize(simd_normalize(elbowPos - grip) + outward * 0.5 + simd_float3(0, -0.3, 0))
        case .bottomsUp: down = simd_float3(0, 1, 0)
        }
        bell.simdPosition = grip
        bell.simdOrientation = Self.rotation(from: simd_float3(0, -1, 0), to: down)
        if p.hang != .bottomsUp { keepBellOutsideBody() }
    }

    /// Shortest rotation taking unit `a` to unit `b`, also when they point in opposite directions.
    private static func rotation(from a: simd_float3, to b: simd_float3) -> simd_quatf {
        if simd_dot(a, b) < -0.9999 { return simd_quatf(angle: .pi, axis: perpendicular(simd_float3(1, 0, 0), to: a)) }
        return simd_quatf(from: a, to: b)
    }

    /// Body parts as capsules (segment between two joints plus a radius), in world space.
    private func bodyCapsules() -> [(simd_float3, simd_float3, Float)] {
        func w(_ n: SCNNode) -> simd_float3 { simd_float3(n.worldPosition) }
        var caps: [(simd_float3, simd_float3, Float)] = [
            (w(hip[0]), w(hip[1]), 0.12),              // pelvis
            (w(spineLower), w(spineUpper), 0.13),      // belly
            (w(spineUpper), w(neck), 0.16),            // chest
            (w(neck), w(head), 0.11),                  // head
        ]
        for i in 0..<2 {
            caps.append((w(hip[i]), w(knee[i]), 0.075))  // thigh
            caps.append((w(knee[i]), w(ankle[i]), 0.06)) // shin
        }
        return caps
    }

    /// Swings the ball about the handle (which stays in the hand, never moving the body) so it doesn't sink
    /// into a body part or the floor.
    private func keepBellOutsideBody() {
        let ballRadius: Float = 0.095
        let reach: Float = 0.13
        let grip = bell.simdPosition
        var center = grip + bell.simdOrientation.act(simd_float3(0, -reach, 0))
        let caps = bodyCapsules()
        for _ in 0..<8 {
            for (a, b, r) in caps {
                let ab = b - a
                let t = simd_clamp(simd_dot(center - a, ab) / max(simd_length_squared(ab), 1e-6), 0, 1)
                let closest = a + ab * t
                var d = center - closest
                let minDist = r + ballRadius + 0.005
                let dist = simd_length(d)
                if dist < minDist {
                    if dist < 1e-4 { d = simd_float3(0, 0, 1) } // dead centre: push forward
                    center = closest + simd_normalize(d) * minDist
                }
            }
            center.y = max(center.y, ballRadius)
            center = grip + simd_normalize(center - grip) * reach
        }
        bell.simdOrientation = Self.rotation(from: simd_float3(0, -1, 0), to: simd_normalize(center - grip))
    }
}

extension MannequinRig {
    /// Every node `apply` moves, by name, for `--export-web` (Tools/WebExport.swift): the web app draws the same
    /// shapes and moves them with transforms baked here.
    var exportBones: [(name: String, node: SCNNode)] {
        var bones: [(String, SCNNode)] = [("pelvis", pelvis), ("spineLower", spineLower), ("spineUpper", spineUpper), ("neck", neck), ("head", head)]
        for (i, side) in ["L", "R"].enumerated() {
            bones += [("hip" + side, hip[i]), ("knee" + side, knee[i]), ("ankle" + side, ankle[i]),
                      ("shoulder" + side, shoulder[i]), ("armTwist" + side, armTwist[i]), ("elbow" + side, elbow[i]), ("hand" + side, hand[i])]
        }
        bones.append(("bell", bell))
        return bones
    }

    var bellVisible: Bool { !bell.isHidden }

    /// Body parts each material glows for (a material shared by several shapes lists them once).
    func parts(of material: SCNMaterial) -> [BodyPart] {
        bodyParts.filter { $0.value.contains { $0 === material } }.map(\.key).sorted { $0.rawValue < $1.rawValue }
    }
}

/// Drives the rig every frame from an exercise's motion loop.
final class MannequinController: NSObject, SCNSceneRendererDelegate {
    /// The 3D view's backdrop: a shade under the studio-grey ground so the view reads as a window on it.
    static let groundColor = NSColor(srgbRed: 0.89, green: 0.89, blue: 0.875, alpha: 1)
    let scene = SCNScene()
    let rig = MannequinRig()
    var motion: Motion
    var focus: [BodyPart]
    private(set) var exerciseID: String
    var speed: Double = 1
    var paused = false
    /// Current phase label ("Hips back"), published back to SwiftUI at most a few times a second.
    var onPhase: ((String) -> Void)?

    private var clock: Double = 0
    private var lastTime: TimeInterval?
    private var lastPhase = ""
    private let propsNode = SCNNode()

    init(exercise: Exercise) {
        motion = exercise.motion
        focus = exercise.focus
        exerciseID = exercise.id
        super.init()
        buildScene()
        setProps(exercise.motion.props)
    }

    func show(_ exercise: Exercise) {
        motion = exercise.motion
        focus = exercise.focus
        exerciseID = exercise.id
        clock = 0
        setProps(exercise.motion.props)
    }

    private func setProps(_ props: [Prop]) {
        propsNode.childNodes.forEach { $0.removeFromParentNode() }
        let solid = SCNMaterial()
        solid.lightingModel = .physicallyBased
        solid.diffuse.contents = NSColor(white: 0.5, alpha: 1)
        solid.roughness.contents = 0.8
        // Walls are see-through so they never hide the figure, whichever way the camera turns.
        let glass = SCNMaterial()
        glass.lightingModel = .constant
        glass.diffuse.contents = NSColor(white: 0.75, alpha: 0.18)
        glass.blendMode = .alpha
        glass.writesToDepthBuffer = false
        glass.isDoubleSided = true
        func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, at x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ m: SCNMaterial = solid) {
            let n = SCNNode(geometry: SCNBox(width: w, height: h, length: l, chamferRadius: min(w, h, l) * 0.2))
            n.geometry?.firstMaterial = m
            n.position = SCNVector3(x, y, z)
            propsNode.addChildNode(n)
        }
        func legs(width w: CGFloat, depth d: CGFloat, height h: CGFloat, at x: CGFloat, _ z: CGFloat) {
            for dx in [-w / 2 + 0.03, w / 2 - 0.03] {
                for dz in [-d / 2 + 0.03, d / 2 - 0.03] { box(0.035, h, 0.035, at: x + dx, h / 2, z + dz) }
            }
        }
        for prop in props {
            switch prop {
            case .chair(let z):
                let z = CGFloat(z), back: CGFloat = z < 0 ? -1 : 1
                box(0.46, 0.05, 0.44, at: 0, 0.45, z)
                legs(width: 0.46, depth: 0.44, height: 0.43, at: 0, z)
                box(0.46, 0.45, 0.04, at: 0, 0.68, z + back * 0.21)
            case .wall(let z):
                box(1.8, 2.3, 0.06, at: 0, 1.15, CGFloat(z) + (z < 0 ? -0.03 : 0.03), glass)
            case .sideWall(let x):
                box(0.06, 2.3, 1.8, at: CGFloat(x) + (x < 0 ? -0.03 : 0.03), 1.15, 0, glass)
            case .desk(let x, let z):
                box(1.1, 0.04, 0.6, at: CGFloat(x), 0.73, CGFloat(z) + 0.3)
                legs(width: 1.1, depth: 0.6, height: 0.71, at: CGFloat(x), CGFloat(z) + 0.3)
            case .step(let at, let height):
                box(0.5, CGFloat(height), 0.36, at: CGFloat(at.x), CGFloat(height) / 2, CGFloat(at.z))
            }
        }
    }

    private func buildScene() {
        scene.rootNode.addChildNode(rig.root)
        scene.rootNode.addChildNode(propsNode)

        let floor = SCNFloor()
        floor.reflectivity = 0
        let fm = SCNMaterial()
        fm.diffuse.contents = NSColor(white: 0.7, alpha: 1)
        floor.firstMaterial = fm
        scene.rootNode.addChildNode(SCNNode(geometry: floor))
        // Fade the floor into the background toward the horizon so the figure stands on the studio-grey ground.
        scene.fogColor = Self.groundColor
        scene.fogStartDistance = 4
        scene.fogEndDistance = 12

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 1100
        key.light?.castsShadow = true
        key.light?.shadowRadius = 6
        key.light?.shadowSampleCount = 8
        key.light?.shadowColor = NSColor(white: 0, alpha: 0.45)
        key.eulerAngles = SCNVector3(-1.0, 0.6, 0)
        scene.rootNode.addChildNode(key)

        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .ambient
        fill.light?.intensity = 450
        scene.rootNode.addChildNode(fill)

        // Three-quarter side view, framed so a standing figure with a bell locked out overhead (about 2.2 m) fits.
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.projectionDirection = .vertical
        camera.camera?.fieldOfView = 42
        camera.position = SCNVector3(2.7, 1.4, 2.15)
        camera.look(at: SCNVector3(0, 1.0, 0))
        camera.name = "camera"
        scene.rootNode.addChildNode(camera)
    }

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastTime.map { min(time - $0, 0.1) } ?? 0
        lastTime = time
        if !paused { clock += dt * speed }
        let (pose, phase) = motion.sample(at: clock)
        rig.apply(pose)
        rig.highlight(focus, pulse: 0.5 + 0.5 * sin(time * 3))
        if phase != lastPhase {
            lastPhase = phase
            DispatchQueue.main.async { [weak self] in self?.onPhase?(phase) }
        }
    }
}

struct MannequinView: NSViewRepresentable {
    let exercise: Exercise
    var speed: Double
    var paused: Bool
    @Binding var phase: String

    func makeCoordinator() -> MannequinController {
        MannequinController(exercise: exercise)
    }

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = context.coordinator.scene
        view.delegate = context.coordinator
        view.pointOfView = context.coordinator.scene.rootNode.childNode(withName: "camera", recursively: false)
        view.allowsCameraControl = true
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = MannequinController.groundColor
        view.rendersContinuously = true
        view.isPlaying = true
        return view
    }

    func updateNSView(_ view: SCNView, context: Context) {
        let c = context.coordinator
        if c.exerciseID != exercise.id {
            c.show(exercise)
        }
        c.speed = speed
        c.paused = paused
        c.onPhase = { phase = $0 }
    }
}

/// Offscreen contact sheet of an exercise's motion, for checking poses without opening the app
/// (`KettlebellCoach --render <id,id|all> <folder>`). One row per keyframe and one halfway through each move;
/// columns are a three-quarter view, a side view (figure facing left) and a front view.
enum PoseSheet {
    static func render(_ exercise: Exercise, to url: URL, cell: CGFloat = 320) throws {
        let controller = MannequinController(exercise: exercise)
        controller.scene.background.contents = NSColor(white: 0.12, alpha: 1)
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = controller.scene
        let views = [
            (SCNVector3(2.7, 1.6, 2.8), SCNVector3(0, 0.95, 0)),
            (SCNVector3(4.0, 1.0, 0), SCNVector3(0, 0.95, 0)),
            (SCNVector3(0, 1.3, 4.0), SCNVector3(0, 0.95, 0)),
        ]
        let cameras = views.map { position, target -> SCNNode in
            let node = SCNNode()
            node.camera = SCNCamera()
            node.camera?.fieldOfView = 44
            node.position = position
            node.look(at: target)
            controller.scene.rootNode.addChildNode(node)
            return node
        }
        let keys = exercise.motion.keyframes
        var rows: [(Pose, String)] = []
        for (i, k) in keys.enumerated() {
            rows.append((k.pose, "\(i + 1). \(k.label)"))
            if keys.count > 1 {
                let next = keys[(i + 1) % keys.count]
                rows.append((Pose.lerp(k.pose, next.pose, 0.5), "\(i + 1)→\((i + 1) % keys.count + 1) halfway"))
            }
        }
        let header: CGFloat = 36
        let size = NSSize(width: cell * CGFloat(cameras.count), height: cell * CGFloat(rows.count) + header)
        let font: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 15), .foregroundColor: NSColor.white]
        let sheet = NSImage(size: size)
        sheet.lockFocus()
        NSColor(white: 0.05, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        (exercise.name + "  (" + exercise.id + ")" as NSString).draw(at: NSPoint(x: 10, y: size.height - 26), withAttributes: font)
        for (r, (pose, label)) in rows.enumerated() {
            controller.rig.apply(pose)
            controller.rig.highlight(exercise.focus, pulse: 0.3)
            let y = size.height - header - CGFloat(r + 1) * cell
            for (c, camera) in cameras.enumerated() {
                renderer.pointOfView = camera
                let image = renderer.snapshot(atTime: 0, with: CGSize(width: cell, height: cell), antialiasingMode: .multisampling4X)
                image.draw(in: NSRect(x: CGFloat(c) * cell, y: y, width: cell - 2, height: cell - 2))
            }
            (label as NSString).draw(at: NSPoint(x: 10, y: y + cell - 26), withAttributes: font)
            let misses = controller.rig.misses
            if !misses.isEmpty {
                let red: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 14), .foregroundColor: NSColor.systemRed]
                (misses.joined(separator: ", ") as NSString).draw(at: NSPoint(x: 10, y: y + 8), withAttributes: red)
            }
            print("\(exercise.id) | \(label) | \(controller.rig.jointReport)" + (misses.isEmpty ? "" : " | MISS: " + misses.joined(separator: ", ")))
        }
        sheet.unlockFocus()
        guard let tiff = sheet.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: url)
    }
}
