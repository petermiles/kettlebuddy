// Program and Tailor from Sources/KettlebellCoach/Model/Program.swift and CheckIn.swift, line for line where it
// matters: `bun run parity` compares these plans with the Swift app's (golden.json).
import { painLevel, place } from './checkin'
import { daysBetween, weekday } from './dates'
import { exercise, ids, lib } from './library'
import { maxIndex, settings, slotTimes, startIndex, weightLabel } from './kettlebell'
import type {
  CheckIn, DayPlan, Exercise, ExerciseProgress, MoveFeedback, Rating, Session, SessionItem, SessionRecord, Side, Change,
} from './types'

export const fundamentalsWeeks = 2

export function isTrainingDay(date: Date) {
  return settings.trainingDays.includes(weekday(date))
}

export function programWeek(start: Date, date: Date) {
  return Math.floor(Math.max(daysBetween(start, date), 0) / 7) + 1
}

/** Most swing reps allowed in one day: 60 in week 3, +10 a week, capped at 150. */
export const swingCap = (week: number) => Math.min(60 + Math.max(week - 3, 0) * 10, 150)

export function progressFor(e: Exercise): ExerciseProgress {
  return { weightIndex: startIndex(e.startWeight), reps: e.repRange[0] }
}

const progressOf = (p: Record<string, ExerciseProgress>, id: string) => p[id] ?? progressFor(exercise(id))

export function swingReps(s: Session) {
  return s.items.filter((i) => i.exerciseID === ids.swing).reduce((t, i) => t + i.sets * (i.reps ?? 0), 0)
}

export const sessionMinutes = (s: Session) => (s.kind === 'mobility' ? 3 : 5)

/** Every set in order, with its side for a per-side move (right, then left). */
export function sideSets(item: SessionItem): { set: number; side?: Side }[] {
  const all: { set: number; side?: Side }[] = []
  const each: (Side | undefined)[] = item.perSide ? (item.onlySide ? [item.onlySide] : ['right', 'left']) : [undefined]
  for (let set = 1; set <= item.sets; set++) for (const side of each) all.push({ set, side })
  if (item.perSide && item.extraSide) all.push({ set: item.sets + 1, side: item.extraSide })
  return all
}

export function amountText(item: SessionItem) {
  const amount = item.reps !== undefined ? `${item.reps} reps` : `${item.seconds ?? 0} s`
  if (!item.perSide) return `${item.sets} × ${amount}`
  const s = item.onlySide ? ` ${item.onlySide} side only` : ' each side'
  return `${item.sets} × ${amount}${s}${item.extraSide ? `, +1 ${item.extraSide}` : ''}`
}

/** One line per exercise, e.g. "Kettlebell deadlift · 2 × 6 reps @ 17.9 lb". */
export function itemLines(s: Session) {
  return s.items.map(
    (i) => `${exercise(i.exerciseID).name} · ${amountText(i)}${i.weightIndex !== undefined ? ` @ ${weightLabel(i.weightIndex)}` : ''}`,
  )
}

/** Moves the app may use this week: unlocked by week and not switched off. */
function unlocked(week: number) {
  return lib.exercises.filter((e) => e.kind !== 'mobility' && e.introWeek <= week && !settings.excluded.includes(e.id))
}

type Key = (number | string)[]
/** Swift tuple comparison: element by element. */
function compareKeys(a: Key, b: Key) {
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return a[i] < b[i] ? -1 : 1
  return 0
}

/** One more move for the end of a session: one you already know that works what the session didn't. */
export function extra(after: Session, week: number, introduced: Set<string>, progress: Record<string, ExerciseProgress>) {
  const done = after.items.map((i) => exercise(i.exerciseID))
  const categories = new Set(done.map((e) => e.category))
  const muscles = new Set(done.flatMap((e) => e.primary))
  const pool = unlocked(week).filter((e) => !done.some((d) => d.id === e.id))
  const known = pool.filter((e) => introduced.has(e.id))
  const rank = (e: Exercise): Key => [categories.has(e.category) ? 1 : 0, new Set(e.primary.filter((m) => muscles.has(m))).size, e.level, e.id]
  let best: Exercise | undefined
  for (const e of known.length ? known : pool) if (!best || compareKeys(rank(e), rank(best)) < 0) best = e
  return best && extraItem(best, progress)
}

/** A move added by hand at the end of a session: two sets (one for mobility) at your progression amount. */
export function extraItem(e: Exercise, progress: Record<string, ExerciseProgress>) {
  return item(e, e.kind === 'mobility' ? 1 : 2, progress, e.perSide, 45, e.timed)
}

export function item(e: Exercise, sets: number, progress: Record<string, ExerciseProgress>, perSide = false, rest = 45, seconds = false): SessionItem {
  const p = progress[e.id] ?? progressFor(e)
  return {
    exerciseID: e.id, sets,
    reps: seconds ? undefined : p.reps,
    seconds: seconds ? p.reps : undefined,
    perSide,
    weightIndex: e.kind === 'bell' ? p.weightIndex : undefined,
    restSeconds: rest,
  }
}

export function mobility(e: Exercise, perSide = false, seconds = false): SessionItem {
  const reps = e.repRange[0]
  return { exerciseID: e.id, sets: 1, reps: seconds ? undefined : reps, seconds: seconds ? reps : undefined, perSide, restSeconds: 10 }
}

/** Hip, thigh, hamstring and ankle moves for sitting all day. Each mobility session gets one, rotating through the day. */
export function lowerBodyPool(): SessionItem[] {
  return [
    mobility(exercise(ids.hipFlexorStretch), true, true),
    mobility(exercise(ids.hamstringStretch), true, true),
    mobility(exercise(ids.ankleRock), true),
    mobility(exercise(ids.quadStretch), true, true),
    mobility(exercise(ids.calfStretch), true, true),
  ]
}

const lowerBodyMove = (rotation: number) => {
  const pool = lowerBodyPool()
  return pool[rotation % pool.length]
}

/** `rotation` picks the lower-body move for mobility sessions; it differs per slot and per day. */
export function session(code: string, swings: boolean, p: Record<string, ExerciseProgress>, rotation = 0): Session {
  const ex = exercise
  switch (code) {
    case 'M1':
      return { id: code, title: 'Neck reset + legs', kind: 'mobility', items: [mobility(ex(ids.chinTuck)), mobility(ex(ids.scapSqueeze)), lowerBodyMove(rotation)] }
    case 'M2':
      return { id: code, title: 'Upper-back opener + legs', kind: 'mobility', items: [mobility(ex(ids.wallAngel)), mobility(ex(ids.thoracicRotation), true), lowerBodyMove(rotation)] }
    case 'M3':
      return { id: code, title: 'Desk unwind + legs', kind: 'mobility', items: [mobility(ex(ids.catCow)), mobility(ex(ids.upperTrapStretch), true, true), lowerBodyMove(rotation)] }
    case 'SA':
      return {
        id: code, title: swings ? 'Swings + squats' : 'Deadlifts + squats', kind: 'strength',
        items: [swings ? item(ex(ids.swing), 3, p, false, 60) : item(ex(ids.deadlift), 2, p), item(ex(ids.gobletSquat), 2, p)],
      }
    case 'SB':
      return {
        id: code, title: 'Row + carry', kind: 'strength',
        items: [item(ex(ids.row), 2, p, true, 30), item(ex(ids.suitcaseMarch), 1, p, true, 20, true)],
      }
    case 'SC':
      return {
        id: code, title: swings ? 'Swings + deadlifts' : 'Squats + deadlifts', kind: 'strength',
        items: [swings ? item(ex(ids.swing), 3, p, false, 60) : item(ex(ids.gobletSquat), 2, p), item(ex(ids.deadlift), 2, p)],
      }
    case 'K1':
      return {
        id: code, title: 'Hinge practice', kind: 'skill',
        items: [
          item(ex(ids.hingeDrill), 1, p, false, 20),
          { exerciseID: ids.deadlift, sets: 1, reps: 5, perSide: false, weightIndex: Math.max(progressOf(p, ids.deadlift).weightIndex - 1, 0), restSeconds: 20 },
        ],
      }
    default: // K2
      if (swings) {
        return {
          id: code, title: 'Swing practice', kind: 'skill',
          items: [
            item(ex(ids.hingeDrill), 1, p, false, 20),
            { exerciseID: ids.swing, sets: 2, reps: 5, perSide: false, weightIndex: progressOf(p, ids.swing).weightIndex, restSeconds: 45 },
          ],
        }
      }
      return {
        id: code, title: 'Squat practice', kind: 'skill',
        items: [{ exerciseID: ids.gobletSquat, sets: 2, reps: 5, perSide: false, weightIndex: Math.max(progressOf(p, ids.gobletSquat).weightIndex - 1, 0), restSeconds: 30 }],
      }
  }
}

export interface PlanInput {
  start: Date
  progress: Record<string, ExerciseProgress>
  checkIn?: CheckIn
  history?: CheckIn[]
  yesterday?: SessionRecord[]
  introduced?: Set<string>
}

export function plan(date: Date, input: PlanInput): DayPlan {
  if (!isTrainingDay(date)) return { slots: [], notes: [] }
  const { start, progress } = input
  const week = programWeek(start, date)
  const swingsUnlocked = week > fundamentalsWeeks
  const mobilityOnly = weekday(date) === settings.mobilityOnlyWeekday
  const pattern = mobilityOnly ? ['M1', 'M2', 'M3'] : ['M1', 'SA', 'K1', 'M2', 'SB', 'K2', 'M3', 'SC']
  const times = slotTimes()
  const kinds = times.map((_, i) => pattern[i % pattern.length])
  const day = Math.max(daysBetween(start, date), 0)
  const sessions = kinds.map((code, i) => session(code, swingsUnlocked, progress, day * kinds.length + i))
  const notes = addVariety(sessions, week, day, input.introduced ?? new Set(), progress, mobilityOnly)
  notes.push(...tailor(sessions, input.checkIn, input.history ?? [], input.yesterday ?? [], day))
  removeExcluded(sessions)
  if (swingsUnlocked) capSwings(sessions, swingCap(week))
  return { slots: sessions.map((s, i) => ({ index: i, minute: times[i], session: s })), notes }
}

/** New move in the first skill session; one known extra move per strength session, rotating daily by role. */
function addVariety(sessions: Session[], week: number, day: number, introduced: Set<string>, progress: Record<string, ExerciseProgress>, mobilityOnly: boolean) {
  if (mobilityOnly) return []
  const notes: string[] = []
  const pool = unlocked(week)
  const base = new Set(sessions.flatMap((s) => s.items.map((i) => i.exerciseID)))

  const fresh = pool.filter((e) => !introduced.has(e.id) && !base.has(e.id))
    .sort((a, b) => compareKeys([a.introWeek, a.level, a.name], [b.introWeek, b.level, b.name]))[0]
  const k = sessions.findIndex((s) => s.kind === 'skill')
  if (fresh && k >= 0) {
    const p = progress[fresh.id] ?? progressFor(fresh)
    const amount = fresh.repRange[0]
    sessions[k] = {
      id: sessions[k].id, title: `New move: ${fresh.name}`, kind: 'skill',
      items: [{
        exerciseID: fresh.id, sets: 2, reps: fresh.timed ? undefined : amount, seconds: fresh.timed ? amount : undefined,
        perSide: fresh.perSide, weightIndex: fresh.kind === 'bell' ? Math.max(p.weightIndex - 1, 0) : undefined, restSeconds: 45,
      }],
    }
    notes.push(`New move today: ${fresh.name}. Light weight, few reps: just learn the shape.`)
  }

  const roles = [['push', 'fullBody'], ['core', 'carry'], ['ballistic', 'squat', 'hinge']]
  let strengthIndex = 0
  for (const s of sessions) {
    if (s.kind !== 'strength') continue
    const cats = roles[strengthIndex % roles.length]
    const inSession = new Set(s.items.map((i) => i.exerciseID))
    const options = pool.filter((e) => introduced.has(e.id) && cats.includes(e.category) && !inSession.has(e.id))
      .sort((a, b) => compareKeys([a.id], [b.id]))
    if (options.length) {
      const e = options[(day + strengthIndex) % options.length]
      const p = progress[e.id] ?? progressFor(e)
      s.items.push({
        exerciseID: e.id, sets: 2, reps: e.timed ? undefined : p.reps, seconds: e.timed ? p.reps : undefined,
        perSide: e.perSide, weightIndex: e.kind === 'bell' ? p.weightIndex : undefined, restSeconds: 45,
      })
    }
    strengthIndex++
  }
  return notes
}

/** Drops exercises you've turned off. Leg mobility picks another allowed move; a session left empty becomes mobility. */
function removeExcluded(sessions: Session[]) {
  const off = new Set(settings.excluded)
  if (!off.size) return
  const pool = lowerBodyPool()
  const lowerAllowed = pool.filter((i) => !off.has(i.exerciseID))
  const mobilityAllowed = [ids.chinTuck, ids.scapSqueeze, ids.wallAngel, ids.catCow].filter((id) => !off.has(id)).map((id) => mobility(exercise(id)))
  sessions.forEach((s, n) => {
    const items: SessionItem[] = []
    for (const it of s.items) {
      if (!off.has(it.exerciseID)) {
        items.push(it)
      } else if (pool.some((p) => p.exerciseID === it.exerciseID)) {
        const swap = lowerAllowed.find((c) => !items.some((i) => i.exerciseID === c.exerciseID))
        if (swap) items.push({ ...swap })
      }
    }
    if (!items.length) sessions[n] = { id: s.id, title: 'Mobility', kind: 'mobility', items: [...mobilityAllowed, ...lowerAllowed].slice(0, 3) }
    else s.items = items
  })
}

/** Trims swing sets, latest session first, until the day fits under the cap. */
function capSwings(sessions: Session[], cap: number) {
  let total = sessions.reduce((t, s) => t + swingReps(s), 0)
  for (let s = sessions.length - 1; s >= 0; s--) {
    for (const it of sessions[s].items) {
      if (it.exerciseID !== ids.swing) continue
      const reps = it.reps ?? 0
      while (total > cap && it.sets > 1) {
        it.sets -= 1
        total -= reps
      }
    }
  }
}

export type Workout = (typeof lib.workouts)[number]

/** Builds a workout as one session, using today's week, your weights, exclusions and leg-move rotation. */
export function workoutSession(w: Workout, start: Date, progress: Record<string, ExerciseProgress>, date = new Date()): Session {
  const swings = programWeek(start, date) > fundamentalsWeeks
  const seed = Math.floor(date.getTime() / 1000 / 3600)
  const parts = w.codes.map((code, i) => session(code, swings, progress, seed + i))
  removeExcluded(parts)
  const items: SessionItem[] = []
  for (const it of parts.flatMap((p) => p.items)) {
    const same = items.find((i) => i.exerciseID === it.exerciseID)
    if (same) same.sets += it.sets
    else items.push({ ...it })
  }
  const kind = parts.some((p) => p.kind === 'strength') ? 'strength' : (parts[0]?.kind ?? 'mobility')
  return { id: `W-${w.id}`, title: w.title, kind, items }
}

// Tailor: adjusts a day's sessions to today's check-in and the last few days.

const loadAreas = (id: string) => lib.tailor.loads[id] ?? exercise(id).muscleAreas

/** Areas a mobility move eases: its muscles plus any area whose `helps` list names it. */
function eases(id: string) {
  const set = new Set(exercise(id).muscleAreas)
  for (const [area, list] of Object.entries(lib.tailor.helps)) if (list.includes(id)) set.add(area)
  return set
}

export const feltTooHard = (r: SessionRecord) => r.rating === 'tooHard' || (r.feedback ?? []).some((f) => f.rating === 'tooHard')

export function tailor(sessions: Session[], checkIn: CheckIn | undefined, history: CheckIn[], yesterday: SessionRecord[], seed: number): string[] {
  const notes: string[] = []
  if (!checkIn) return notes
  const c = checkIn

  /** Worst pain among the areas a move loads, on one side or (side undefined) the worse side. */
  const level = (id: string, side?: Side): [number, string | undefined] => {
    let worst: string | undefined
    let worstLevel = -1
    for (const a of loadAreas(id)) {
      const l = painLevel(c, a, side)
      if (l > worstLevel) {
        worst = a
        worstLevel = l
      }
    }
    return [worst ? worstLevel : 0, worst]
  }
  const workingSide = (it: SessionItem): Side | undefined => {
    if (!it.perSide) return undefined
    const l = level(it.exerciseID, 'left')[0]
    const r = level(it.exerciseID, 'right')[0]
    if (l >= 2 && r < 2) return 'right'
    if (r >= 2 && l < 2) return 'left'
    return undefined
  }
  const usable = (it: SessionItem) => level(it.exerciseID)[0] < 2 || workingSide(it) !== undefined

  const noted = new Set<string>()
  const note = (key: string, text: string) => {
    if (!noted.has(key)) {
      noted.add(key)
      notes.push(text)
    }
  }

  const fitSides = (it: SessionItem) => {
    if (!it.perSide) return
    const name = exercise(it.exerciseID).name
    const side = workingSide(it)
    if (side) {
      it.onlySide = side
      const area = level(it.exerciseID, side === 'left' ? 'right' : 'left')[1]
      note(`side${it.exerciseID}`, `${name}: ${side} side only today (${area ? place(c, area) : 'other side'} pain).`)
      return
    }
    if (exercise(it.exerciseID).kind !== 'mobility') return
    for (const area of [...eases(it.exerciseID)].sort()) {
      const l = painLevel(c, area, 'left')
      const r = painLevel(c, area, 'right')
      if (Math.max(l, r) !== 1 || Math.min(l, r) !== 0) continue
      const s: Side = l > r ? 'left' : 'right'
      it.extraSide = s
      note(`extra${it.exerciseID}`, `${name}: an extra set on your ${s} side for your ${place(c, area)}.`)
      return
    }
  }

  const sore = lib.painAreas.map((a) => a.key).filter((a) => painLevel(c, a) > 0).sort((a, b) => painLevel(c, b) - painLevel(c, a))
  let preferred: string[] = []
  for (const area of sore) for (const id of lib.tailor.helps[area] ?? []) if (!preferred.includes(id)) preferred.push(id)
  const pool = lowerBodyPool().filter(usable)
  preferred = preferred.filter((id) => pool.some((p) => p.exerciseID === id))
  const choices = preferred.length ? pool.filter((p) => preferred.includes(p.exerciseID)) : pool
  if (preferred.length) notes.push(`Leg mobility today targets your ${sore.slice(0, 3).map((a) => place(c, a)).join(', ')}.`)

  const hardYesterday = yesterday.filter(feltTooHard).length >= 2
  const trimSet = c.energy === 'low' || hardYesterday
  if (c.energy === 'low') notes.push('Low energy: one fewer set in each strength session.')
  if (hardYesterday) notes.push('Yesterday felt too hard twice: one fewer set today.')
  if (c.nerve) {
    notes.push('Sharp, shooting, numb or tingling pain: strength work is off today, mobility only. If it keeps happening, see a doctor or physio.')
  }

  const lower = { index: seed }
  sessions.forEach((s, n) => {
    if (s.kind === 'mobility') {
      if (choices.length && s.items.length) {
        s.items[s.items.length - 1] = { ...choices[lower.index % choices.length] }
        lower.index += 1
      }
      return
    }
    if (c.nerve) {
      sessions[n] = recovery(s.id, choices, lower)
      return
    }
    s.items = s.items.flatMap((orig) => {
      const it = { ...orig }
      const [lvl, area] = level(it.exerciseID)
      const name = exercise(it.exerciseID).name
      if (lvl >= 3 && !workingSide(it)) {
        note(`drop${it.exerciseID}`, `${name} is off today (${place(c, area!)} pain is severe).`)
        return []
      }
      if (lvl === 2 && !workingSide(it)) {
        it.sets = Math.max(it.sets - 1, 1)
        if (it.reps !== undefined) it.reps = exercise(it.exerciseID).repRange[0]
        if (it.weightIndex !== undefined) it.weightIndex = Math.max(it.weightIndex - 1, 0)
        note(`light${it.exerciseID}`, `${name} is lighter today (${place(c, area!)} pain).`)
      } else if (trimSet) {
        it.sets = Math.max(it.sets - 1, 1)
      }
      return [it]
    })
    if (!s.items.length) sessions[n] = recovery(s.id, choices, lower)
  })
  for (const s of sessions) for (const it of s.items) fitSides(it)

  const days = [c, ...history.filter((h) => h.day !== c.day).sort((a, b) => compareKeys([b.day], [a.day]))]
  for (const { key } of lib.painAreas) {
    let streak = 0
    while (streak < days.length && painLevel(days[streak], key) >= 2) streak++
    if (streak >= 3) {
      notes.push(`Your ${place(c, key)} has hurt ${streak} check-ins in a row. If it isn't easing, get it looked at by a doctor or physio.`)
    }
  }
  return notes
}

function recovery(id: string, choices: SessionItem[], lower: { index: number }): Session {
  const items = [mobility(exercise(ids.catCow)), mobility(exercise(ids.thoracicRotation), true)]
  if (choices.length) {
    items.push({ ...choices[lower.index % choices.length] })
    if (choices.length > 1) items.push({ ...choices[(lower.index + 1) % choices.length] })
    lower.index += 2
  }
  return { id, title: 'Recovery mobility', kind: 'mobility', items }
}

// Progression: feedback after each session moves weight and reps.

/** Too easy steps up, too hard steps down: one bell step, the move's rep (or seconds) step, or both. */
export function applyFeedback(p: ExerciseProgress, f: MoveFeedback, e: Exercise): ExerciseProgress {
  if (!f.change || f.rating === 'right') return p
  const step = f.rating === 'tooEasy' ? 1 : -1
  const next = { ...p }
  if (f.change !== 'reps' && e.kind === 'bell') next.weightIndex = Math.min(Math.max(p.weightIndex + step, 0), maxIndex())
  if (f.change !== 'weight') next.reps = Math.max(p.reps + step * e.repStep, 1)
  return next
}

export const ratingLabels: Record<Rating, string> = { tooEasy: 'Too easy', right: 'About right', tooHard: 'Too hard' }

/** e.g. "More weight" / "Fewer reps" / "Longer". */
export function changeLabel(change: Change, up: boolean, timed: boolean) {
  if (change === 'weight') return up ? 'More weight' : 'Less weight'
  if (change === 'reps') return timed ? (up ? 'Longer' : 'Shorter') : up ? 'More reps' : 'Fewer reps'
  return 'Both'
}

/** e.g. "One-arm row (hand on desk): Too easy, next time more weight and more reps". */
export function feedbackSummary(f: MoveFeedback) {
  const e = exercise(f.exerciseID)
  if (!f.change || f.rating === 'right') return `${e.name}: ${ratingLabels[f.rating]}`
  const up = f.rating === 'tooEasy'
  const what = f.change === 'both'
    ? `${changeLabel('weight', up, e.timed)} and ${changeLabel('reps', up, e.timed).toLowerCase()}`
    : changeLabel(f.change, up, e.timed)
  return `${e.name}: ${ratingLabels[f.rating]}, next time ${what.toLowerCase()}`
}
