import SceneKit
import SwiftUI

private func rad(_ deg: Double) -> CGFloat { CGFloat(deg * .pi / 180) }

/// A wooden-mannequin figure built from capsules and spheres. Faces +z, y is up.
/// Its left side is +x (s = +1), its right side is -x (s = -1).
final class MannequinRig {
    static let thigh: CGFloat = 0.44, shin: CGFloat = 0.43, ankleHeight: CGFloat = 0.07
    static let upperArm: CGFloat = 0.29, forearm: CGFloat = 0.27
    static let hipOffset: CGFloat = 0.1, shoulderOffset: CGFloat = 0.19

    let root = SCNNode()
    private let pelvis = SCNNode()
    private let spineLower = SCNNode(), spineUpper = SCNNode(), neck = SCNNode(), head = SCNNode()
    private var hip: [SCNNode] = [], knee: [SCNNode] = [], ankle: [SCNNode] = []
    private var shoulder: [SCNNode] = [], armTwist: [SCNNode] = [], elbow: [SCNNode] = [], hand: [SCNNode] = []
    private let bell = SCNNode()
    private var bodyParts: [BodyPart: [SCNMaterial]] = [:]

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
        // Legs: index 0 = left, 1 = right.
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
        // The straighter leg is the standing leg: keep its foot planted at the origin.
        // Whole-body tilt (floor work): rotate the pelvis, which carries legs and spine.
        pelvis.eulerAngles = SCNVector3(rad(p.bodyPitch), 0, -rad(p.bodyRoll))
        if let height = p.hipHeight {
            pelvis.position = SCNVector3(0, CGFloat(height), 0)
        } else if p.kneel {
            // Right knee on the floor: the right thigh holds the pelvis up.
            let h = rad(p.hipR)
            pelvis.position = SCNVector3(0, Self.thigh * cos(h) + 0.06, -Self.thigh * sin(h) - 0.25)
        } else {
            let stance = reach[0].down >= reach[1].down ? reach[0] : reach[1]
            pelvis.position = SCNVector3(0, stance.down + Self.ankleHeight, -stance.fwd)
        }

        // Spine: half the lean at each segment, curve adds to the upper back.
        spineLower.eulerAngles = SCNVector3(rad(p.lean / 2), rad(p.twist / 2), 0)
        spineUpper.eulerAngles = SCNVector3(rad(p.lean / 2 + p.curve), rad(p.twist / 2), 0)
        neck.eulerAngles = SCNVector3(rad(p.neck), 0, -rad(p.neckTilt))
        head.position = SCNVector3(0, 0.17, -CGFloat(p.headBack))

        // Arms: armFwd is in world terms, so add back the torso's pitch.
        let torsoPitch = p.lean + p.curve + p.bodyPitch
        let arms = [(p.armFwdL, p.armOutL, p.armTwistL, p.elbowL), (p.armFwdR, p.armOutR, p.armTwistR, p.elbowR)]
        for (i, (fwd, out, tw, el)) in arms.enumerated() {
            let s: Double = i == 0 ? 1 : -1
            shoulder[i].eulerAngles = SCNVector3(-rad(fwd + torsoPitch), 0, rad(s * out))
            armTwist[i].eulerAngles = SCNVector3(0, rad(s * tw), 0)
            elbow[i].eulerAngles = SCNVector3(-rad(el), 0, 0)
        }

        placeBell(p)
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
        let down: simd_float3 = p.hang == .alongArm ? simd_normalize(grip - elbowPos) : simd_float3(0, -1, 0)
        bell.simdPosition = grip
        bell.simdOrientation = simd_quatf(from: simd_float3(0, -1, 0), to: down)
        keepBellOutsideBody()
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

    /// Moves the bell (never the body) so the ball doesn't sink into a body part or the floor.
    private func keepBellOutsideBody() {
        let ballRadius: Float = 0.095
        let ballOffset = simd_float3(0, -0.13, 0)
        var center = bell.simdPosition + bell.simdOrientation.act(ballOffset)
        let start = center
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
        }
        bell.simdPosition += center - start
    }
}

/// Drives the rig every frame from an exercise's motion loop.
final class MannequinController: NSObject, SCNSceneRendererDelegate {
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

    init(exercise: Exercise) {
        motion = exercise.motion
        focus = exercise.focus
        exerciseID = exercise.id
        super.init()
        buildScene()
    }

    func show(_ exercise: Exercise) {
        motion = exercise.motion
        focus = exercise.focus
        exerciseID = exercise.id
        clock = 0
    }

    private func buildScene() {
        scene.rootNode.addChildNode(rig.root)

        let floor = SCNFloor()
        floor.reflectivity = 0
        let fm = SCNMaterial()
        fm.diffuse.contents = NSColor(white: 0.22, alpha: 1)
        floor.firstMaterial = fm
        scene.rootNode.addChildNode(SCNNode(geometry: floor))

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

        // Three-quarter side view, framed so a standing figure (about 1.85 m) fills roughly 80% of the view height.
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.projectionDirection = .vertical
        camera.camera?.fieldOfView = 38
        camera.position = SCNVector3(2.5, 1.3, 1.95)
        camera.look(at: SCNVector3(0, 0.93, 0))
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
        view.backgroundColor = NSColor(white: 0.12, alpha: 1)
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
