// Checks the web port of the program against plans the Swift app built (scripts/golden.json, from
// `bun run export`). Run in the same time zone as the export: `bun run parity`.
import { fromDayKey } from '../src/model/dates'
import { decodeSettings, defaultSettings, nearestIndex, setProgramSettings } from '../src/model/kettlebell'
import { initLibrary } from '../src/model/library'
import { extra, plan, programWeek, tailor, workoutSession } from '../src/model/program'
import type { CheckIn, Equipment, LibraryFile, SessionRecord } from '../src/model/types'

const dir = new URL('../public/data/', import.meta.url)
const library = await Bun.file(new URL('library.json', dir)).json() as LibraryFile
initLibrary(library)
const golden = await Bun.file(new URL('golden.json', import.meta.url)).json()

/** JSON without undefined fields and with sorted keys, so absent optionals compare equal to Swift's omitted keys. */
function clean(v: unknown): unknown {
  if (Array.isArray(v)) return v.map(clean)
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.entries(v).filter(([, x]) => x !== undefined).sort(([a], [b]) => (a < b ? -1 : 1)).map(([k, x]) => [k, clean(x)]))
  }
  return v
}
const noon = (key: string) => {
  const d = fromDayKey(key)!
  d.setHours(12)
  return d
}

let failures = 0
function check(name: string, actual: unknown, expected: unknown) {
  const a = JSON.stringify(clean(actual))
  const e = JSON.stringify(clean(expected))
  if (a === e) return
  failures++
  console.log(`✗ ${name}\n  web:   ${a.slice(0, 1200)}\n  swift: ${e.slice(0, 1200)}`)
}

for (const p of golden.plans) {
  const i = p.input
  setProgramSettings(decodeSettings(i.settings))
  const start = noon(i.start)
  const date = noon(i.date)
  const introduced = new Set<string>(i.introduced)
  const result = plan(date, {
    start, progress: i.progress, checkIn: i.checkIn as CheckIn | undefined, history: i.history as CheckIn[],
    yesterday: i.yesterday as SessionRecord[], introduced,
  })
  check(`${p.name}: slots`, result.slots, p.slots)
  check(`${p.name}: notes`, result.notes, p.notes)
  const week = programWeek(start, date)
  check(`${p.name}: extras`, result.slots.map((s) => extra(s.session, week, introduced, i.progress) ?? null), p.extras)
}

setProgramSettings(defaultSettings())
const at = new Date(golden.workoutDate)
const progress = golden.plans[1].input.progress
for (const w of golden.workouts) {
  const workout = library.workouts.find((x) => x.id === w.id)!
  const sessions = [workoutSession(workout, noon('2026-12-14'), progress, at)]
  check(`workout ${w.id}`, sessions[0], w.session)
  const notes = tailor(sessions, golden.workoutCheckIn as CheckIn, [], [], 0)
  check(`workout ${w.id} tailored`, sessions[0], w.tailored)
  check(`workout ${w.id} notes`, notes, w.notes)
}

for (const n of golden.nearest) {
  const e = n.equipment as Equipment
  const got: number[] = []
  for (let lb = 5; lb <= 60; lb += 2.5) got.push(nearestIndex(lb, e))
  check(`nearest ${JSON.stringify(e)}`, got, n.indexes)
}

const total = golden.plans.length * 3 + golden.workouts.length * 3 + golden.nearest.length
console.log(failures ? `${failures} of ${total} checks differ` : `All ${total} checks match the Swift app`)
process.exit(failures ? 1 : 0)
