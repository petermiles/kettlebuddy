// Start-of-day check-in: energy and where it hurts (UI/CheckInView.swift and UI/BodyDiagram.swift).
import { useMemo, useState } from 'preact/hooks'
import { areaLabel, checkInSummary, energyLabels, painLevel, painLevels, setPainLevel, sides } from '../model/checkin'
import { dayKey, iso } from '../model/dates'
import { lib } from '../model/library'
import type { BodyMapMuscle, CheckIn, Energy, Side } from '../model/types'
import { Caps, Key, LevelBadge, painColors, useStore } from './kit'

export function CheckInScreen({ existing, close, finish }: { existing?: CheckIn; close: () => void; finish: (c: CheckIn) => void }) {
  const store = useStore()
  const today = dayKey(new Date())
  const [c, setC] = useState<CheckIn>(existing ?? { day: today, energy: 'okay', pain: {}, nerve: false, note: '', at: iso(new Date()) })
  const recent = store.checkIns.filter((x) => x.day !== today).slice(-5).reverse()

  return (
    <div class="layer" role="dialog" aria-label="Morning check-in">
      <div class="layer-inner">
        <div class="layer-top">
          <Caps>Morning check-in</Caps>
          <Key size="small" onClick={close}>close</Key>
        </div>
        <h1 class="title-lg">how's your body today?</h1>
        <section class="stack">
          <Caps>Energy</Caps>
          <div class="row-wrap" role="group" aria-label="Energy">
            {(Object.keys(energyLabels) as Energy[]).map((e) => (
              <Key selected={c.energy === e} onClick={() => setC({ ...c, energy: e })}>{energyLabels[e].toLowerCase()}</Key>
            ))}
          </div>
        </section>
        <section class="stack">
          <Caps>Where does it hurt?</Caps>
          <BodyDiagram checkIn={c} change={setC} />
        </section>
        <label class="check-row">
          <input type="checkbox" checked={c.nerve} onChange={(e) => setC({ ...c, nerve: e.currentTarget.checked })} />
          <span>Sharp, shooting, numb or tingling pain anywhere</span>
        </label>
        <input class="field" placeholder="Anything else? (optional)" value={c.note} onInput={(e) => setC({ ...c, note: e.currentTarget.value })} aria-label="Note" />
        <section class="card stack">
          <Caps>Recent days</Caps>
          {recent.length === 0 && <p class="soft small">Your first check-in. From tomorrow, earlier days show here and feed into the plan.</p>}
          {recent.map((r) => (
            <div class="stack" style={{ gap: 2 }}>
              <span class="medium mono">{r.day}</span>
              <span class="soft small">{checkInSummary(r)}</span>
            </div>
          ))}
        </section>
        <div class="layer-foot">
          <Key tone="signal" size="big" wide onClick={() => finish({ ...c, at: iso(new Date()) })}>build today's plan</Key>
        </div>
      </div>
    </div>
  )
}

interface Part {
  area?: string
  side?: Side
  d: string
}

interface Figure {
  parts: Part[]
  badges: { area: string; side: Side; x: number; y: number }[]
}

/** Area-weighted centroid of a flat x, y polygon, plus its area. */
function centroid(points: number[]) {
  const n = points.length / 2
  let twice = 0
  let cx = 0
  let cy = 0
  let sx = 0
  let sy = 0
  for (let i = 0; i < n; i++) {
    const j = (i + 1) % n
    const [x0, y0, x1, y1] = [points[2 * i], points[2 * i + 1], points[2 * j], points[2 * j + 1]]
    const cross = x0 * y1 - x1 * y0
    twice += cross
    cx += (x0 + x1) * cross
    cy += (y0 + y1) * cross
    sx += x0
    sy += y0
  }
  if (Math.abs(twice) <= 1) return { x: sx / n, y: sy / n, size: 0 }
  return { x: cx / (3 * twice), y: cy / (3 * twice), size: Math.abs(twice) / 2 }
}

/** The body side a polygon is on: left of the midline is the body's right when it faces you. */
const sideOf = (x: number, facing: boolean): Side => ((x < 500) === facing ? 'right' : 'left')
const path = (polygons: number[][]) => polygons.map((p) => `M${p.slice(0, 2).join(',')}L${p.slice(2).join(',')}Z`).join('')

function figureParts(muscles: BodyMapMuscle[], facing: boolean): Figure {
  const parts: Part[] = []
  const found = new Map<string, { x: number; y: number; size: number }[]>()
  for (const m of muscles) {
    const polys = m.polygons.filter((p) => p.length >= 6)
    if (!m.area) {
      parts.push({ d: path(polys) })
      continue
    }
    for (const side of sides) {
      const mine = polys.filter((p) => sideOf(centroid(p).x, facing) === side)
      if (mine.length) parts.push({ area: m.area, side, d: path(mine) })
    }
    const list = found.get(m.area) ?? []
    list.push(...polys.map(centroid))
    found.set(m.area, list)
  }
  // A badge per limb or side, not per fragment: skip slivers under a quarter of the area's largest polygon.
  const badges: Figure['badges'] = []
  for (const [area, list] of found) {
    const largest = Math.max(...list.map((e) => e.size))
    for (const e of list) if (e.size >= largest * 0.25) badges.push({ area, side: sideOf(e.x, facing), x: e.x, y: e.y })
  }
  return { parts, badges }
}

/** Front and back figures: tap a muscle group on the side that hurts to cycle mild → moderate → severe → none. */
function BodyDiagram({ checkIn, change }: { checkIn: CheckIn; change: (c: CheckIn) => void }) {
  const front = useMemo(() => figureParts(lib.bodyMap.front, true), [])
  const back = useMemo(() => figureParts(lib.bodyMap.back, false), [])
  const [last, setLast] = useState<string | null>(null)
  const cycle = (area: string, side: Side) => {
    const next = (painLevel(checkIn, area, side) + 1) % 4
    change(setPainLevel(checkIn, area, side, next))
    setLast(`${areaLabel(area, side)}: ${painLevels[next]}`)
  }
  const marked = lib.painAreas.flatMap((a) => sides.map((s) => ({ area: a.key, side: s, level: painLevel(checkIn, a.key, s) }))).filter((m) => m.level > 0)

  const figure = (title: string, f: Figure, canvas: number, facing: boolean) => (
    <div class="stack grow" style={{ alignItems: 'center', gap: 4, maxWidth: 220 }}>
      <div class="spread" style={{ width: '100%' }}>
        <Caps>{facing ? 'R' : 'L'}</Caps><Caps tone="ink">{title}</Caps><Caps>{facing ? 'L' : 'R'}</Caps>
      </div>
      <svg viewBox={`0 0 1000 ${canvas}`} style={{ width: '100%', height: 'auto', touchAction: 'manipulation' }} aria-hidden="true">
        {f.parts.map((p) => {
          if (!p.area || !p.side) return <path d={p.d} fill="rgba(198,198,193,0.55)" />
          const level = painLevel(checkIn, p.area, p.side)
          return (
            <path d={p.d} fill={level > 0 ? painColors[level] : 'var(--key)'} stroke={level > 0 ? 'rgba(20,20,20,0.55)' : 'var(--hair)'}
              stroke-width="5" style={{ cursor: 'pointer' }} onClick={() => cycle(p.area!, p.side!)} />
          )
        })}
        {f.badges.map((b) => {
          const level = painLevel(checkIn, b.area, b.side)
          if (!level) return null
          return (
            <g style={{ pointerEvents: 'none' }}>
              <circle cx={b.x} cy={b.y} r="48" fill={painColors[level]} stroke="var(--ink)" stroke-width="7" />
              <text x={b.x} y={b.y + 21} text-anchor="middle" font-size="60" font-weight="700" fill={level >= 3 ? '#fff' : 'var(--ink)'}>{level}</text>
            </g>
          )
        })}
      </svg>
    </div>
  )

  return (
    <div class="stack">
      <div class="row" style={{ alignItems: 'flex-start', justifyContent: 'center', gap: 20 }}>
        {figure('Front', front, lib.bodyMap.frontHeight, true)}
        {figure('Back', back, lib.bodyMap.backHeight, false)}
      </div>
      <div class="row-wrap small">
        {[1, 2, 3].map((l) => <span class="row" style={{ gap: 6 }}><LevelBadge level={l} /> {painLevels[l]}</span>)}
      </div>
      <p class="small" style={{ minHeight: '1.5em', color: last ? 'var(--ink)' : 'var(--soft)' }} aria-live="polite">
        {last ?? 'Tap where it hurts, on that side. Tap again to make it worse; a 4th tap clears it.'}
      </p>
      {marked.length === 0 ? (
        <p class="soft small">Nothing marked: no pain today.</p>
      ) : (
        <div class="row-wrap">
          {marked.map((m) => (
            <Key size="small" onClick={() => cycle(m.area, m.side)} aria-label={`${areaLabel(m.area, m.side)}, ${painLevels[m.level]}. Tap to make it worse; after severe it clears.`}>
              <LevelBadge level={m.level} /> <span style={{ textTransform: 'none' }}>{areaLabel(m.area, m.side)} · {painLevels[m.level]}</span>
            </Key>
          ))}
        </div>
      )}
      <details>
        <summary class="small">Mark pain from a list instead</summary>
        <div class="stack" style={{ paddingTop: 10 }}>
          {lib.painAreas.map((a) => (
            <div class="spread small">
              <span>{a.label}</span>
              <div class="row" style={{ gap: 6 }}>
                {sides.map((s) => (
                  <label class="row" style={{ gap: 4 }}>
                    <span class="soft tiny">{s === 'left' ? 'L' : 'R'}</span>
                    <select class="field inline" style={{ padding: '4px 28px 4px 8px', fontSize: 15 }} value={painLevel(checkIn, a.key, s)}
                      aria-label={areaLabel(a.key, s)}
                      onChange={(e) => change(setPainLevel(checkIn, a.key, s, +e.currentTarget.value))}>
                      {painLevels.map((l, i) => <option value={i}>{l}</option>)}
                    </select>
                  </label>
                ))}
              </div>
            </div>
          ))}
        </div>
      </details>
    </div>
  )
}
