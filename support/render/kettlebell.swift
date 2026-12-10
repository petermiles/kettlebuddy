// Renders the cast-iron kettlebell on the website: swift support/render/kettlebell.swift out.png [yaw]
// The bell is a lathed body plus a swept handle, lit by a studio environment (softbox + strip light),
// on a transparent background; support/render/compose.py adds the floor shadow.
import AppKit
import SceneKit

let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "kettlebell.png"
let yaw = args.count > 2 ? Float(args[2])! : -0.5

func mesh(_ v: [SCNVector3], _ n: [SCNVector3], _ idx: [Int32]) -> SCNGeometry {
    SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(normals: n)],
                elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
}

/// Smooth surface of revolution around y from a (radius, height) profile.
func lathe(_ profile: [(r: Float, y: Float)], segments: Int = 220) -> SCNGeometry {
    var v: [SCNVector3] = [], n: [SCNVector3] = [], idx: [Int32] = []
    for (i, p) in profile.enumerated() {
        let a = profile[max(i - 1, 0)], b = profile[min(i + 1, profile.count - 1)]
        let dr = b.r - a.r, dy = b.y - a.y
        let len = max(sqrt(dr * dr + dy * dy), 1e-6)
        let (nr, ny) = (dy / len, -dr / len)
        for s in 0...segments {
            let t = Float(s) / Float(segments) * 2 * .pi
            v.append(SCNVector3(p.r * cos(t), p.y, p.r * sin(t)))
            n.append(SCNVector3(nr * cos(t), ny, nr * sin(t)))
        }
    }
    let ring = segments + 1
    for i in 0..<(profile.count - 1) {
        for s in 0..<segments {
            let a = Int32(i * ring + s), b = a + 1, c = Int32((i + 1) * ring + s), d = c + 1
            idx += [a, c, b, b, c, d]
        }
    }
    return mesh(v, n, idx)
}

/// A tube of `radius` swept along a planar (z = 0) polyline.
func sweep(_ path: [SIMD2<Float>], radius: Float, sides: Int = 72) -> SCNGeometry {
    var v: [SCNVector3] = [], n: [SCNVector3] = [], idx: [Int32] = []
    for (i, p) in path.enumerated() {
        let a = path[max(i - 1, 0)], b = path[min(i + 1, path.count - 1)]
        let t = simd_normalize(b - a)
        let normal = SIMD2<Float>(-t.y, t.x)
        for s in 0...sides {
            let ang = Float(s) / Float(sides) * 2 * .pi
            let dir = SIMD3<Float>(normal.x * cos(ang), normal.y * cos(ang), sin(ang))
            v.append(SCNVector3(p.x + radius * dir.x, p.y + radius * dir.y, radius * dir.z))
            n.append(SCNVector3(dir.x, dir.y, dir.z))
        }
    }
    let ring = sides + 1
    for i in 0..<(path.count - 1) {
        for s in 0..<sides {
            let a = Int32(i * ring + s), b = a + 1, c = Int32((i + 1) * ring + s), d = c + 1
            idx += [a, b, c, b, d, c]
        }
    }
    return mesh(v, n, idx)
}

/// Catmull-Rom through control points.
func spline(_ pts: [SIMD2<Float>], steps: Int = 40) -> [SIMD2<Float>] {
    var out: [SIMD2<Float>] = []
    for i in 0..<(pts.count - 1) {
        let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, pts.count - 1)]
        for s in 0..<steps {
            let t = Float(s) / Float(steps), t2 = t * t, t3 = t2 * t
            let a = 2 * p1, b = p2 - p0, c = 2 * p0 - 5 * p1 + 4 * p2 - p3, d = -p0 + 3 * p1 - 3 * p2 + p3
            out.append(0.5 * (a + b * t + c * t2 + d * t3))
        }
    }
    out.append(pts.last!)
    return out
}

let iron = SCNMaterial()
iron.lightingModel = .physicallyBased
iron.diffuse.contents = NSColor(white: 0.035, alpha: 1)
iron.roughness.contents = 0.55
iron.metalness.contents = 0.0
// Cast-iron grain: a fine random height field, tiled.
let grain = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8, samplesPerPixel: 1, hasAlpha: false, isPlanar: false, colorSpaceName: .deviceWhite, bytesPerRow: 0, bitsPerPixel: 0)!
var rng = SystemRandomNumberGenerator()
for y in 0..<512 { for x in 0..<512 { grain.setColor(NSColor(white: CGFloat(UInt8.random(in: 96...160, using: &rng)) / 255, alpha: 1), atX: x, y: y) } }
iron.normal.contents = grain.cgImage!
iron.normal.intensity = 1.0
iron.normal.wrapS = .repeat
iron.normal.wrapT = .repeat
iron.normal.contentsTransform = SCNMatrix4MakeScale(10, 10, 1)

// Body profile: flat base, full belly, narrowing shoulder where the handle meets it.
// An ellipse (rx 1, ry 0.95) cut flat by the floor where its radius is 0.62.
var profile: [(r: Float, y: Float)] = [(0, 0), (0.62, 0)]
let t0: Float = -acos(0.62), t1: Float = .pi / 2, cy: Float = -0.95 * sin(t0)
for k in 0...120 {
    let t = t0 + (t1 - t0) * Float(k) / 120
    profile.append((r: cos(t), y: cy + 0.95 * sin(t)))
}
let body = SCNNode(geometry: lathe(profile))
body.geometry!.firstMaterial = iron

let handlePath = spline([
    [-0.5, 1.15], [-0.6, 1.55], [-0.66, 1.95], [-0.56, 2.3], [-0.3, 2.42], [0.3, 2.42], [0.56, 2.3], [0.66, 1.95], [0.6, 1.55], [0.5, 1.15],
])
let handle = SCNNode(geometry: sweep(handlePath, radius: 0.125))
handle.geometry!.firstMaterial = iron

let bell = SCNNode()
bell.addChildNode(body)
bell.addChildNode(handle)
bell.eulerAngles = SCNVector3(0, CGFloat(yaw), 0)

let scene = SCNScene()
scene.background.contents = NSColor.clear
scene.rootNode.addChildNode(bell)

// Studio environment (equirectangular): dim grey room, a large softbox upper left, a tall strip light right.
let envRep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2048, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: envRep)
NSGraphicsContext.current!.cgContext.translateBy(x: 0, y: 1024)
NSGraphicsContext.current!.cgContext.scaleBy(x: 1, y: -1)
do {
    let r = NSRect(x: 0, y: 0, width: 2048, height: 1024)
    NSColor(white: 0.16, alpha: 1).setFill(); r.fill()
    NSGradient(colors: [NSColor(white: 0.42, alpha: 1), NSColor(white: 0.12, alpha: 1)])!.draw(in: NSRect(x: 0, y: 0, width: 2048, height: 512), angle: -90)
    NSColor(white: 1, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 380, y: 170, width: 420, height: 230), xRadius: 40, yRadius: 40).fill()
    NSColor(white: 0.85, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: 1430, y: 220, width: 90, height: 420), xRadius: 30, yRadius: 30).fill()
    NSColor(white: 0.55, alpha: 1).setFill()
    NSBezierPath(rect: NSRect(x: 0, y: 760, width: 2048, height: 264)).fill()
}
NSGraphicsContext.restoreGraphicsState()
scene.lightingEnvironment.contents = envRep.cgImage!
scene.lightingEnvironment.intensity = 0.75

// Physical area lights give the long soft highlights a studio softbox makes on iron.
func area(_ size: (Float, Float), intensity: CGFloat, at p: SCNVector3) {
    let l = SCNLight()
    l.type = .area
    l.areaType = .rectangle
    l.areaExtents = simd_float3(size.0, size.1, 1)
    l.intensity = intensity
    l.doubleSided = false
    let n = SCNNode()
    n.light = l
    n.position = p
    n.look(at: SCNVector3(0, 1.1, 0))
    scene.rootNode.addChildNode(n)
}
area((6.0, 4.5), intensity: 4200, at: SCNVector3(-3.6, 4.6, 3.2))
area((0.6, 4.0), intensity: 1800, at: SCNVector3(3.8, 2.0, 1.2))
area((4.0, 0.8), intensity: 4000, at: SCNVector3(0.5, 3.2, -4.5))

let cam = SCNCamera()
cam.fieldOfView = 16
cam.wantsHDR = true
cam.wantsExposureAdaptation = false
cam.exposureOffset = -0.5
let camNode = SCNNode()
camNode.camera = cam
camNode.position = SCNVector3(0, 3.6, 11.5)
camNode.look(at: SCNVector3(0, 1.15, 0))
scene.rootNode.addChildNode(camNode)

let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
renderer.scene = scene
renderer.pointOfView = camNode
let image = renderer.snapshot(atTime: 0, with: CGSize(width: 2000, height: 2000), antialiasingMode: .multisampling4X)
let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote", out, rep.hasAlpha ? "alpha" : "opaque")
