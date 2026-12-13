// The 3D wooden mannequin (UI/Mannequin.swift). Its shapes and every frame of every move come baked from the Mac app's
// own rig and inverse kinematics (`--export-web`), so both apps show the same motion; this file only draws and plays it.
import {
  AmbientLight, BoxGeometry, BufferGeometry, CapsuleGeometry, Color, CylinderGeometry, DirectionalLight, Fog, Group, Mesh,
  MeshBasicMaterial, MeshStandardMaterial, PCFShadowMap, PerspectiveCamera, PlaneGeometry, Quaternion, Scene, SphereGeometry,
  SRGBColorSpace, TorusGeometry, Vector3, WebGLRenderer,
} from 'three'
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js'
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js'

interface Shape {
  type: 'capsule' | 'sphere' | 'box' | 'torus' | 'cylinder'
  radius?: number
  height?: number
  size?: [number, number, number]
  chamfer?: number
  ring?: number
  pipe?: number
  position: [number, number, number]
  quaternion: [number, number, number, number]
  scale: [number, number, number]
  color: [number, number, number, number]
  metalness: number
  roughness: number
  parts: string[]
}

interface Rig {
  bones: { name: string; shapes: Shape[] }[]
  fps: number
}

export interface Motion {
  id: string
  fps: number
  cycle: number
  /** Per frame, every bone's x, y, z, qx, qy, qz, qw in thousandths. */
  frames: number[][]
  bell: boolean[]
  keyframes: { hold: number; move: number; label: string }[]
  props: Prop[]
  focus: string[]
}

type Prop =
  | { type: 'chair'; z: number }
  | { type: 'wall'; z: number }
  | { type: 'sideWall'; x: number }
  | { type: 'desk'; x: number; z: number }
  | { type: 'step'; at: [number, number, number]; height: number }

/** The 3D view's backdrop: a shade under the studio-grey ground. */
const backdrop = new Color().setRGB(0.89, 0.89, 0.875, SRGBColorSpace)
const glow = new Color().setRGB(1, 0.45, 0.1, SRGBColorSpace)
const black = new Color(0)

let rigPromise: Promise<Rig> | undefined
const motions = new Map<string, Promise<Motion>>()

const loadRig = () => (rigPromise ??= fetch('data/motion/rig.json').then((r) => r.json() as Promise<Rig>))

export function loadMotion(id: string) {
  let m = motions.get(id)
  if (!m) {
    m = fetch(`data/motion/${encodeURIComponent(id)}.json`).then((r) => r.json() as Promise<Motion>)
    motions.set(id, m)
  }
  return m
}

/** Phase label at `t` seconds into the loop, the way Motion.sample picks it. */
function phaseAt(m: Motion, t: number) {
  const k = m.keyframes
  if (k.length < 2) return k[0]?.label ?? ''
  let time = t % m.cycle
  for (let i = 0; i < k.length; i++) {
    if (time < k[i].hold) return k[i].label
    time -= k[i].hold
    if (time < k[i].move) return k[(i + 1) % k.length].label
    time -= k[i].move
  }
  return k[0].label
}

function geometry(s: Shape): BufferGeometry {
  switch (s.type) {
    case 'capsule':
      return new CapsuleGeometry(s.radius!, Math.max(s.height! - 2 * s.radius!, 0.001), 6, 16)
    case 'sphere':
      return new SphereGeometry(s.radius!, 24, 16)
    case 'box': {
      const [w, h, l] = s.size!
      return s.chamfer ? new RoundedBoxGeometry(w, h, l, 3, s.chamfer) : new BoxGeometry(w, h, l)
    }
    case 'torus':
      // SceneKit's torus lies in the xz plane; three's in xy.
      return new TorusGeometry(s.ring!, s.pipe!, 12, 32).rotateX(Math.PI / 2)
    case 'cylinder':
      return new CylinderGeometry(s.radius!, s.radius!, s.height!, 32)
  }
}

/** One view of the figure: what it plays and how. Only the newest attached view is on screen. */
export interface Viewer {
  show(motion: Motion): void
  speed: number
  paused: boolean
  onPhase?: (label: string) => void
  dispose(): void
}

interface ViewState {
  container: HTMLElement
  label: string
  viewer: Viewer
  motion?: Motion
  clock: number
  lastPhase: string
}

/** Views in attach order; the last one owns the canvas. */
const views: ViewState[] = []
let engine: Promise<Engine> | undefined

interface Engine {
  activate(view: ViewState | undefined): void
}

/**
 * Shows the figure in `container`. The app keeps one WebGL renderer for its whole life and moves its canvas between
 * views: browsers cap WebGL contexts (iOS especially), and creating and dropping one per screen gets WebGL blocked.
 */
export async function attachViewer(container: HTMLElement, label: string): Promise<Viewer> {
  const e = await (engine ??= createEngine())
  const state: ViewState = { container, label, clock: 0, lastPhase: '', viewer: undefined! }
  state.viewer = {
    speed: 1,
    paused: false,
    show(m) {
      state.motion = m
      state.clock = 0
      state.lastPhase = ''
      if (views.at(-1) === state) e.activate(state)
    },
    dispose() {
      const i = views.indexOf(state)
      if (i < 0) return
      views.splice(i, 1)
      if (i === views.length) e.activate(views.at(-1))
    },
  }
  views.push(state)
  e.activate(state)
  return state.viewer
}

async function createEngine(): Promise<Engine> {
  const rig = await loadRig()
  const renderer = new WebGLRenderer({ antialias: true })
  const canvas = renderer.domElement
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2))
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = PCFShadowMap
  const scene = new Scene()
  scene.background = backdrop
  scene.fog = new Fog(backdrop, 4, 12)

  const floor = new Mesh(new PlaneGeometry(60, 60), new MeshStandardMaterial({ color: new Color().setRGB(0.7, 0.7, 0.7, SRGBColorSpace), roughness: 1 }))
  floor.rotation.x = -Math.PI / 2
  floor.receiveShadow = true
  scene.add(floor)

  const key = new DirectionalLight(0xffffff, 2.6)
  // The Mac scene's key light points along (-0.305, -0.841, -0.446) (euler -1.0, 0.6): light from the opposite side.
  key.position.set(0.305, 0.841, 0.446).multiplyScalar(5)
  key.castShadow = true
  key.shadow.mapSize.set(1024, 1024)
  key.shadow.radius = 6
  Object.assign(key.shadow.camera, { left: -2, right: 2, top: 2.5, bottom: -1, near: 0.5, far: 15 })
  scene.add(key, new AmbientLight(0xffffff, 1.1))

  canvas.setAttribute('role', 'img')
  const camera = new PerspectiveCamera(42, 1, 0.05, 50)
  camera.position.set(2.7, 1.4, 2.15)
  const controls = new OrbitControls(camera, canvas)
  controls.target.set(0, 1, 0)
  controls.enablePan = false
  controls.minDistance = 1.5
  controls.maxDistance = 7
  controls.maxPolarAngle = Math.PI / 2 - 0.02
  controls.update()

  // One group per bone, placed in world space every frame; its shapes sit in the bone's own frame.
  const glowing: { material: MeshStandardMaterial; parts: string[] }[] = []
  const bones = rig.bones.map((b) => {
    const group = new Group()
    for (const s of b.shapes) {
      const material = new MeshStandardMaterial({
        color: new Color().setRGB(s.color[0], s.color[1], s.color[2], SRGBColorSpace),
        metalness: s.metalness, roughness: s.roughness,
      })
      if (s.parts.length) glowing.push({ material, parts: s.parts })
      const mesh = new Mesh(geometry(s), material)
      mesh.position.fromArray(s.position)
      mesh.quaternion.fromArray(s.quaternion)
      mesh.scale.fromArray(s.scale)
      mesh.castShadow = true
      group.add(mesh)
    }
    scene.add(group)
    return group
  })
  const bell = bones[rig.bones.findIndex((b) => b.name === 'bell')]
  const props = new Group()
  scene.add(props)

  let current: ViewState | undefined
  let propsFor: Motion | undefined
  let last = performance.now()
  let frame = 0
  const qa = new Quaternion()
  const qb = new Quaternion()
  const va = new Vector3()
  const vb = new Vector3()

  const resize = new ResizeObserver(() => {
    const { clientWidth: w, clientHeight: h } = canvas
    if (!w || !h) return
    renderer.setSize(w, h, false)
    camera.aspect = w / h
    camera.updateProjectionMatrix()
  })
  resize.observe(canvas)

  const loop = (time: number) => {
    frame = requestAnimationFrame(loop)
    const dt = Math.min((time - last) / 1000, 0.1)
    last = time
    const view = current
    const m = view?.motion
    if (!view || !m || !m.frames.length) return
    if (propsFor !== m) {
      propsFor = m
      buildProps(props, m.props)
    }
    if (!view.viewer.paused) view.clock += dt * view.viewer.speed
    const clock = view.clock
    const count = m.frames.length
    const t = m.keyframes.length > 1 ? (clock % m.cycle) * m.fps : 0
    const i0 = Math.floor(t) % count
    const i1 = (i0 + 1) % count
    const f = t - Math.floor(t)
    const a = m.frames[i0]
    const b = m.frames[i1]
    bones.forEach((g, n) => {
      const o = n * 7
      va.set(a[o], a[o + 1], a[o + 2])
      vb.set(b[o], b[o + 1], b[o + 2])
      g.position.lerpVectors(va, vb, f).multiplyScalar(0.001)
      qa.set(a[o + 3], a[o + 4], a[o + 5], a[o + 6]).normalize()
      qb.set(b[o + 3], b[o + 4], b[o + 5], b[o + 6]).normalize()
      g.quaternion.slerpQuaternions(qa, qb, f)
    })
    bell.visible = m.bell[i0]
    // The parts the move is about pulse orange.
    const pulse = 0.5 + 0.5 * Math.sin((time / 1000) * 3)
    for (const { material, parts } of glowing) {
      const on = parts.some((p) => m.focus.includes(p))
      material.emissive.copy(on ? glow : black)
      material.emissiveIntensity = on ? 0.25 + 0.35 * pulse : 0
    }
    const label = phaseAt(m, clock)
    if (label !== view.lastPhase) {
      view.lastPhase = label
      view.viewer.onPhase?.(label)
    }
    controls.update()
    renderer.render(scene, camera)
  }

  return {
    activate(view) {
      current = view
      cancelAnimationFrame(frame)
      if (!view) {
        canvas.remove()
        return
      }
      if (canvas.parentElement !== view.container) view.container.prepend(canvas)
      canvas.setAttribute('aria-label', view.label)
      last = performance.now()
      frame = requestAnimationFrame(loop)
    },
  }
}

/** Simple furniture so hands and feet have something to touch; walls are see-through. */
function buildProps(group: Group, props: Prop[]) {
  for (const child of [...group.children]) {
    group.remove(child)
    if (child instanceof Mesh) child.geometry.dispose()
  }
  const solid = new MeshStandardMaterial({ color: new Color().setRGB(0.5, 0.5, 0.5, SRGBColorSpace), roughness: 0.8 })
  const glass = new MeshBasicMaterial({ color: new Color().setRGB(0.75, 0.75, 0.75, SRGBColorSpace), transparent: true, opacity: 0.18, depthWrite: false })
  const box = (w: number, h: number, l: number, x: number, y: number, z: number, m: MeshStandardMaterial | MeshBasicMaterial = solid) => {
    const mesh = new Mesh(new RoundedBoxGeometry(w, h, l, 2, Math.min(w, h, l) * 0.2), m)
    mesh.position.set(x, y, z)
    mesh.castShadow = m === solid
    mesh.receiveShadow = true
    group.add(mesh)
  }
  const legs = (w: number, d: number, h: number, x: number, z: number) => {
    for (const dx of [-w / 2 + 0.03, w / 2 - 0.03]) for (const dz of [-d / 2 + 0.03, d / 2 - 0.03]) box(0.035, h, 0.035, x + dx, h / 2, z + dz)
  }
  for (const p of props) {
    switch (p.type) {
      case 'chair': {
        const back = p.z < 0 ? -1 : 1
        box(0.46, 0.05, 0.44, 0, 0.45, p.z)
        legs(0.46, 0.44, 0.43, 0, p.z)
        box(0.46, 0.45, 0.04, 0, 0.68, p.z + back * 0.21)
        break
      }
      case 'wall':
        box(1.8, 2.3, 0.06, 0, 1.15, p.z + (p.z < 0 ? -0.03 : 0.03), glass)
        break
      case 'sideWall':
        box(0.06, 2.3, 1.8, p.x + (p.x < 0 ? -0.03 : 0.03), 1.15, 0, glass)
        break
      case 'desk':
        box(1.1, 0.04, 0.6, p.x, 0.73, p.z + 0.3)
        legs(1.1, 0.6, 0.71, p.x, p.z + 0.3)
        break
      case 'step':
        box(0.5, p.height, 0.36, p.at[0], p.height / 2, p.at[2])
        break
    }
  }
}
