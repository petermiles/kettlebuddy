// Stats over time (ProgressTab in UI/Dashboard.swift), with hand-drawn SVG charts.
import type { ComponentChildren } from 'preact'
import { useState } from 'preact/hooks'
import { painLevel, painLevels } from '../model/checkin'
import { addDays, dayKey, startOfDay } from '../model/dates'
import { startIndex, weight, weightLabel, maxIndex } from '../model/kettlebell'
import { ids, lib } from '../model/library'
import type { Exercise } from '../model/types'
import { Caps, LevelBadge, Segmented, useStore } from './kit'

export function ProgressTab() {
  const store = useStore()
  const [days, setDays] = useState(28)
  const today = startOfDay(new Date())
  const from = addDays(today, -(days - 1))
  const recent = store.records.filter((r) => new Date(r.at) >= from)
  const totals = store.weekTotals()
  // Moves you've worked with (a target or a change on record); the rest sit behind "all bell moves".
  const bellMoves = lib.exercises.filter((e) => e.kind === 'bell')
  const yours = bellMoves.filter((e) => store.progress[e.id] || store.progressHistory.some((h) => h.exerciseID === e.id))
  const others = bellMoves.filter((e) => !yours.includes(e))
  const targetRow = (e: Exercise) => {
    const p = store.progressOf(e.id)
    const changed = store.progressHistory.findLast((h) => h.exerciseID === e.id)?.date
    return (
      <tr>
        <td>{e.name}</td>
        <td class="medium mono" style={{ whiteSpace: 'nowrap' }}>{weightLabel(p.weightIndex)}</td>
        <td class="mono" style={{ whiteSpace: 'nowrap' }}>{p.reps} {e.id === ids.suitcaseMarch || e.timed ? 's' : 'reps'}</td>
        <td class="soft">{changed ? new Date(changed).toLocaleDateString(undefined, { month: 'short', day: 'numeric' }) : 'Starting point'}</td>
      </tr>
    )
  }
  const skips = store.records.filter((r) => r.status === 'skipped' && r.reason).slice(-8).reverse()
  const stats: [number, string][] = [
    [store.streak(), 'day streak'], [totals.sessions, 'sessions this week'], [totals.swings, 'swings this week'],
    [totals.minutes, 'minutes this week'], [recent.filter((r) => r.status === 'done').length, `sessions in ${days} days`],
  ]

  return (
    <div class="page">
      <div class="spread">
        <h1 class="title">progress</h1>
        <Segmented label="Range" value={days} options={[[14, '2 wk'], [28, '4 wk'], [84, '12 wk']]} onChange={setDays} />
      </div>
      <div class="display" style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(110px, 1fr))', gap: 16 }}>
        {stats.map(([v, l]) => (
          <div class="stack" style={{ gap: 2 }}>
            <div class="mono" style={{ fontSize: 38, fontWeight: 300, lineHeight: 1.1 }}>{v}</div>
            <Caps tone="screen">{l}</Caps>
          </div>
        ))}
      </div>

      <Box title="current targets">
        <table class="table">
          <thead><tr><th>Move</th><th>Weight</th><th>Reps</th><th>Last change</th></tr></thead>
          <tbody>{yours.map(targetRow)}</tbody>
        </table>
        {yours.length === 0 && <p class="soft small">Targets show here once you've done a bell move.</p>}
        <details>
          <summary class="small">All bell moves ({others.length} more)</summary>
          <table class="table" style={{ marginTop: 8 }}><tbody>{others.map(targetRow)}</tbody></table>
        </details>
      </Box>

      <Box title="sessions per day">
        {new Set(recent.map((r) => r.day)).size < 2 ? <Empty height={160} /> : <SessionsChart days={days} from={from} />}
        <div class="row-wrap tiny soft">
          <span><Swatch color="var(--ink)" /> done</span><span><Swatch color="var(--signal)" /> skipped</span><span><Swatch color="var(--hair)" /> missed</span>
        </div>
      </Box>

      <Box title="bell weight by exercise">
        {yours.length === 0 ? <Empty height={90} /> : (
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(220px, 1fr))', gap: 20 }}>
            {yours.map((e) => <WeightChart exercise={e} />)}
          </div>
        )}
      </Box>

      <Box title="pain from your check-ins"><PainGrid /></Box>

      {skips.length > 0 && (
        <Box title="recent skip reasons">
          {skips.map((r) => <div class="small"><span class="soft mono">{r.day}</span> {r.title} <span class="soft">— {r.reason}</span></div>)}
        </Box>
      )}
    </div>
  )
}

function Box({ title, children }: { title: string; children: ComponentChildren }) {
  return (
    <section class="stack">
      <h2 class="heading-sm">{title}</h2>
      <div class="card stack" style={{ overflowX: 'auto' }}>{children}</div>
    </section>
  )
}

const Empty = ({ height }: { height: number }) => <div class="chart-empty" style={{ minHeight: height }}>Charts fill in after a few days of sessions</div>
const Swatch = ({ color }: { color: string }) => (
  <span style={{ display: 'inline-block', width: 10, height: 10, borderRadius: 2, background: color, marginRight: 4 }} />
)

/** Stacked bars per day: done, skipped, missed. */
function SessionsChart({ days, from }: { days: number; from: Date }) {
  const store = useStore()
  const w = 340
  const h = 150
  const pad = { l: 20, b: 18, t: 6 }
  const counts = Array.from({ length: days }, (_, i) => {
    const key = dayKey(addDays(from, i))
    const rs = store.records.filter((r) => r.day === key)
    return { key, done: rs.filter((r) => r.status === 'done').length, skipped: rs.filter((r) => r.status === 'skipped').length, missed: rs.filter((r) => r.status === 'missed').length }
  })
  const max = Math.max(4, ...counts.map((c) => c.done + c.skipped + c.missed))
  const bw = (w - pad.l) / days
  const y = (n: number) => h - pad.b - ((h - pad.b - pad.t) * n) / max
  return (
    <svg viewBox={`0 0 ${w} ${h}`} style={{ width: '100%', height: 'auto' }} role="img" aria-label="Sessions per day">
      {[0, Math.ceil(max / 2), max].map((n) => (
        <g>
          <line x1={pad.l} x2={w} y1={y(n)} y2={y(n)} stroke="var(--hair)" />
          <text x={pad.l - 6} y={y(n) + 4} text-anchor="end" font-size="11" fill="var(--soft)">{n}</text>
        </g>
      ))}
      {counts.map((c, i) => {
        let base = 0
        return (['done', 'skipped', 'missed'] as const).map((k) => {
          const n = c[k]
          if (!n) return null
          const rect = <rect x={pad.l + i * bw + 1} width={Math.max(bw - 2, 1)} y={y(base + n)} height={y(base) - y(base + n)} fill={k === 'done' ? 'var(--ink)' : k === 'skipped' ? 'var(--signal)' : 'var(--hair)'} />
          base += n
          return rect
        })
      })}
      {counts.map((c, i) => (i % Math.ceil(days / 5) === 0 ? (
        <text x={pad.l + i * bw + bw / 2} y={h - 4} text-anchor="middle" font-size="11" fill="var(--soft)">{c.key.slice(5)}</text>
      ) : null))}
    </svg>
  )
}

/** One bell move's weight over time: a step line, or a note until there are two days of data. */
function WeightChart({ exercise: e }: { exercise: Exercise }) {
  const store = useStore()
  const start = startIndex(e.startWeight)
  const points = [
    { t: store.startDate.getTime(), w: weight(start) },
    ...store.progressHistory.filter((h) => h.exerciseID === e.id).map((h) => ({ t: Date.parse(h.date), w: weight(h.weightIndex) })),
    { t: Date.now(), w: weight(store.progress[e.id]?.weightIndex ?? start) },
  ]
  const span = points[points.length - 1].t - points[0].t
  const w = 240
  const h = 64
  const top = weight(maxIndex()) * 1.05
  const x = (t: number) => 4 + ((w - 8) * (t - points[0].t)) / Math.max(span, 1)
  const y = (v: number) => h - 4 - ((h - 8) * v) / top
  let d = `M${x(points[0].t)},${y(points[0].w)}`
  for (const p of points.slice(1)) d += `H${x(p.t)}V${y(p.w)}`
  return (
    <div class="stack" style={{ gap: 6 }}>
      <div class="spread small">
        <span class="medium">{e.name}</span>
        <span class="mono medium tiny">{weightLabel(store.progress[e.id]?.weightIndex ?? start)}</span>
      </div>
      {span < 86_400_000 ? <Empty height={64} /> : (
        <svg viewBox={`0 0 ${w} ${h}`} style={{ width: '100%', height: 'auto', background: 'var(--ground)', borderRadius: 8 }} role="img" aria-label={`${e.name} weight over time`}>
          <path d={d} fill="none" stroke="var(--ink)" stroke-width="2" />
        </svg>
      )}
    </div>
  )
}

function PainGrid() {
  const store = useStore()
  const checkIns = store.checkIns.slice(-21)
  const areas = lib.painAreas.filter((a) => checkIns.some((c) => painLevel(c, a.key) > 0))
  if (!checkIns.length || !areas.length) return <p class="soft small">{checkIns.length ? 'No pain reported. Nice.' : 'No check-ins yet.'}</p>
  return (
    <div class="stack">
      <div style={{ overflowX: 'auto' }}>
        <table style={{ borderCollapse: 'separate', borderSpacing: 3 }}>
          <thead>
            <tr><th />{checkIns.map((c) => <th class="soft" style={{ fontSize: 10, fontWeight: 400 }}>{c.day.slice(5)}</th>)}</tr>
          </thead>
          <tbody>
            {areas.map((a) => (
              <tr>
                <td class="small" style={{ whiteSpace: 'nowrap', paddingRight: 6 }}>{a.label}</td>
                {checkIns.map((c) => {
                  const level = painLevel(c, a.key)
                  return <td style={{ textAlign: 'center' }} title={`${a.label} on ${c.day}: ${painLevels[level]}`}>{level > 0 ? <LevelBadge level={level} size={18} /> : <span style={{ display: 'inline-block', width: 18, height: 18, borderRadius: '50%', background: 'rgba(20,20,20,0.07)' }} />}</td>
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <Caps>1 mild · 2 moderate · 3 severe</Caps>
    </div>
  )
}
