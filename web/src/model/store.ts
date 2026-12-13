// Store from Sources/KettlebellCoach/Model/Store.swift, kept in localStorage as the same log.json the Mac app writes.
import { addDays, dayKey, iso, minuteOfDay, startOfDay } from './dates'
import { decodeSettings, maxIndex, nearestIndex, pounds, setProgramSettings, startIndex } from './kettlebell'
import { exercise, findExercise, lib } from './library'
import {
  applyFeedback, extra, isTrainingDay, itemLines, plan as buildPlan, programWeek, progressFor, sessionMinutes, swingReps,
} from './program'
import type {
  CheckIn, CustomWorkout, DayPlan, ExerciseProgress, MoveFeedback, ProgressEntry, Session, SessionItem, SessionRecord, Settings, Slot,
  Status, StoreFile,
} from './types'

const storageKey = 'kettlebell-buddy/log.json'

/** Days that count toward the streak need at least this many finished sessions. */
export const streakThreshold = 4
/** Slot indexes at or above this are extra sessions (redos, workouts started by hand). */
export const extraSlotBase = 100

export class Store {
  startDate: Date
  records: SessionRecord[]
  progress: Record<string, ExerciseProgress>
  checkIns: CheckIn[]
  settings: Settings
  progressHistory: ProgressEntry[]
  customWorkouts: CustomWorkout[]
  /** The Mac app's reminder bookkeeping: kept as it came, so an exported log round-trips. */
  reminders: StoreFile['reminders']
  onboardingDone: boolean
  private listeners = new Set<() => void>()
  /** Bumped on every change, for views that cache derived data. */
  version = 0

  constructor(file?: StoreFile, onboardingDone = true) {
    const f = file ?? { startDate: iso(new Date()), records: [], progress: {} }
    this.startDate = new Date(f.startDate)
    this.records = f.records ?? []
    this.progress = f.progress ?? {}
    this.checkIns = f.checkIns ?? []
    this.settings = decodeSettings(f.settings)
    this.progressHistory = f.progressHistory ?? []
    this.customWorkouts = f.customWorkouts ?? []
    this.reminders = f.reminders
    this.onboardingDone = f.onboardingDone ?? onboardingDone
    setProgramSettings(this.settings)
  }

  /** The saved log, or a new install (not set up yet) when there is none. A log that can't be read is kept aside. */
  static load(): Store {
    const raw = localStorage.getItem(storageKey)
    if (raw) {
      try {
        return new Store(JSON.parse(raw) as StoreFile)
      } catch {
        localStorage.setItem(`kettlebell-buddy/log-unreadable-${Date.now()}.json`, raw)
      }
    }
    const store = new Store(undefined, false)
    store.save()
    return store
  }

  subscribe(fn: () => void) {
    this.listeners.add(fn)
    return () => this.listeners.delete(fn)
  }

  file(): StoreFile {
    return {
      startDate: iso(this.startDate), records: this.records, progress: this.progress, checkIns: this.checkIns,
      settings: this.settings, progressHistory: this.progressHistory, customWorkouts: this.customWorkouts,
      ...(this.reminders ? { reminders: this.reminders } : {}), onboardingDone: this.onboardingDone,
    }
  }

  /** Swaps in another log wholesale (after an import). */
  replace(file: StoreFile) {
    const next = new Store(file)
    Object.assign(this, { ...next, listeners: this.listeners, version: this.version })
    setProgramSettings(this.settings)
    this.save()
  }

  save() {
    localStorage.setItem(storageKey, JSON.stringify(this.file(), null, 2))
    this.version++
    for (const fn of this.listeners) fn()
  }

  completeOnboarding() {
    if (this.onboardingDone) return
    this.onboardingDone = true
    this.save()
  }

  updateSettings(change: (s: Settings) => Settings) {
    const old = this.settings.equipment
    const next = change(structuredClone(this.settings))
    next.endMinute = Math.max(next.endMinute, next.startMinute + 30)
    this.settings = next
    setProgramSettings(next)
    if (JSON.stringify(next.equipment) !== JSON.stringify(old)) this.remapWeights(old)
    this.save()
  }

  /** After you change your kettlebells, every stored weight moves to the nearest bell you now have. */
  private remapWeights(old: Settings['equipment']) {
    const remap = (i: number) => nearestIndex(pounds(i, old))
    for (const id of Object.keys(this.progress)) this.progress[id] = { ...this.progress[id], weightIndex: remap(this.progress[id].weightIndex) }
    this.progressHistory = this.progressHistory.map((e) => ({ ...e, weightIndex: remap(e.weightIndex) }))
    for (const w of this.customWorkouts) {
      for (const i of w.items) if (i.weightIndex !== undefined) i.weightIndex = remap(i.weightIndex)
    }
  }

  progressOf(id: string) {
    return this.progress[id] ?? progressFor(exercise(id))
  }

  /** Set an exercise's weight and reps by hand (settings). */
  setProgress(id: string, weightIndex: number, reps: number) {
    const p = { weightIndex: Math.min(Math.max(weightIndex, 0), maxIndex()), reps: Math.max(reps, 1) }
    this.progress[id] = p
    this.progressHistory.push({ date: iso(new Date()), exerciseID: id, ...p })
    this.save()
  }

  checkIn(date: Date) {
    const day = dayKey(date)
    return this.checkIns.findLast((c) => c.day === day)
  }

  saveCheckIn(c: CheckIn) {
    this.checkIns = this.checkIns.filter((x) => x.day !== c.day)
    this.checkIns.push(c)
    this.save()
  }

  /** Today's sessions, tailored to today's check-in, the week's earlier check-ins and how the last training day felt. */
  plan(date: Date): DayPlan {
    let prev = addDays(date, -1)
    for (let n = 0; n < 7; n++) if (!isTrainingDay(prev)) prev = addDays(prev, -1)
    const prevKey = dayKey(prev)
    const today = dayKey(date)
    return buildPlan(date, {
      start: this.startDate, progress: this.progress, checkIn: this.checkIn(date),
      history: this.checkIns.filter((c) => c.day < today).slice(-10),
      yesterday: this.records.filter((r) => r.day === prevKey),
      introduced: this.introduced(),
    })
  }

  /** Exercises you've done at least once (from finished sessions' item lines "Name · ..."). */
  introduced() {
    const names = new Set(this.records.filter((r) => r.status === 'done').flatMap((r) => r.items ?? []).map((l) => l.split(' · ')[0]))
    return new Set(lib.exercises.filter((e) => names.has(e.name)).map((e) => e.id))
  }

  /** The move "Want one more?" offers at the end of `session`. */
  suggestedExtra(session: Session, date = new Date()) {
    return extra(session, programWeek(this.startDate, date), this.introduced(), this.progress)
  }

  saveCustomWorkout(w: CustomWorkout) {
    const i = this.customWorkouts.findIndex((x) => x.id === w.id)
    if (i >= 0) this.customWorkouts[i] = w
    else this.customWorkouts.push(w)
    this.save()
  }

  deleteCustomWorkout(id: string) {
    this.customWorkouts = this.customWorkouts.filter((w) => w.id !== id)
    this.save()
  }

  record(day: string, slot: number) {
    return this.records.findLast((r) => r.day === day && r.slot === slot)
  }

  /**
   * Logs a session. Finishing a session that was missed or skipped earlier today replaces that record (made up).
   * A slot that's already logged (a redo) or a negative index (a workout started by hand) is stored as an extra
   * session on its own index. `usedWeights` replaces the planned weight where you used a different one; `feedback`
   * moves each rated move's progression; `extraItems` are moves added at the end.
   */
  log(status: Status, slot: Slot, date: Date, opts: { reason?: string; feedback?: MoveFeedback[]; usedWeights?: Record<string, number>; extraItems?: SessionItem[] } = {}) {
    const feedback = opts.feedback ?? []
    const used = opts.usedWeights ?? {}
    const day = dayKey(date)
    const session: Session = { ...slot.session, items: [...slot.session.items, ...(opts.extraItems ?? [])].map((i) => ({ ...i })) }
    for (const i of session.items) if (used[i.exerciseID] !== undefined) i.weightIndex = used[i.exerciseID]
    let index = slot.index
    if (index >= 0 && status === 'done') {
      const made = this.records.findIndex((r) => r.day === day && r.slot === index && r.status !== 'done')
      if (made >= 0) this.records.splice(made, 1)
    }
    if (index < 0 || this.record(day, index)) {
      if (status === 'missed') return
      index = extraSlotBase + this.records.filter((r) => r.day === day && r.slot >= extraSlotBase).length
    }
    const record: SessionRecord = {
      day, slot: index, snackID: session.id, title: session.title, kind: session.kind, status,
      swingReps: status === 'done' ? swingReps(session) : 0,
      minutes: status === 'done' ? sessionMinutes(session) : 0,
      items: itemLines(session), at: iso(new Date()),
    }
    if (opts.reason !== undefined) record.reason = opts.reason
    if (feedback.length) record.feedback = feedback
    this.records.push(record)
    if (status === 'done') {
      for (const item of session.items) {
        const e = exercise(item.exerciseID)
        if (e.kind === 'mobility') continue
        const note = feedback.find((f) => f.exerciseID === item.exerciseID)
        const w = used[item.exerciseID]
        if (!note && w === undefined) continue
        const old = this.progress[item.exerciseID] ?? progressFor(e)
        let p = { ...old }
        if (w !== undefined) p.weightIndex = w
        if (note) p = applyFeedback(p, note, e)
        if (p.weightIndex !== old.weightIndex || p.reps !== old.reps) {
          this.progressHistory.push({ date: iso(new Date()), exerciseID: item.exerciseID, weightIndex: p.weightIndex, reps: p.reps })
        }
        this.progress[item.exerciseID] = p
      }
    }
    this.save()
  }

  doneCount(date: Date) {
    const day = dayKey(date)
    return this.records.filter((r) => r.day === day && r.status === 'done').length
  }

  /** Consecutive training days with at least `streakThreshold` sessions done; today counts once it qualifies. */
  streak(now = new Date()) {
    let day = startOfDay(now)
    let count = 0
    if (isTrainingDay(day) && this.doneCount(day) >= streakThreshold) count++
    day = addDays(day, -1)
    const first = startOfDay(this.startDate)
    while (day >= first) {
      if (isTrainingDay(day)) {
        if (this.doneCount(day) < streakThreshold) break
        count++
      }
      day = addDays(day, -1)
    }
    return count
  }

  /** This calendar week (Sunday to Saturday): sessions done, swings, minutes and skips. */
  weekTotals(now = new Date()) {
    const start = addDays(startOfDay(now), -now.getDay())
    const end = addDays(start, 7)
    const t = { sessions: 0, swings: 0, minutes: 0, skipped: 0 }
    for (const r of this.records) {
      const at = new Date(r.at)
      if (at < start || at >= end) continue
      if (r.status === 'done') {
        t.sessions++
        t.swings += r.swingReps
        t.minutes += r.minutes
      } else if (r.status === 'skipped') t.skipped++
    }
    return t
  }
}

/** A session started by hand right now (a workout, a redo), outside the schedule. */
export function slotNow(session: Session, date = new Date()): Slot {
  return { index: -1, minute: minuteOfDay(date), session }
}

/** Uppercase like Swift's UUID().uuidString. */
export const newID = () => crypto.randomUUID().toUpperCase()

/** A custom workout item with your current weight for the move (or its starting weight) and the bottom of its rep range. */
export function newCustomItem(exerciseID: string, progress: Record<string, ExerciseProgress>) {
  const e = exercise(exerciseID)
  return {
    id: newID(), exerciseID, sets: e.category === 'mobility' ? 1 : 2, amount: e.repRange[0],
    weightIndex: e.kind === 'bell' ? (progress[e.id]?.weightIndex ?? startIndex(e.startWeight)) : undefined,
  }
}

/** Items whose move still exists, first use of each move only. */
function liveItems(w: CustomWorkout) {
  const seen = new Set<string>()
  return w.items.flatMap((item) => {
    const e = findExercise(item.exerciseID)
    if (!e || seen.has(e.id)) return []
    seen.add(e.id)
    return [{ item, e }]
  })
}

export function customSession(w: CustomWorkout): Session {
  const live = liveItems(w)
  return {
    id: `C-${w.id}`, title: w.name, kind: live.some(({ e }) => e.kind === 'bell') ? 'strength' : 'mobility',
    items: live.map(({ item, e }) => ({
      exerciseID: e.id, sets: item.sets,
      reps: e.timed ? undefined : item.amount, seconds: e.timed ? item.amount : undefined,
      perSide: e.perSide,
      weightIndex: e.kind === 'bell' ? (item.weightIndex ?? startIndex(e.startWeight)) : undefined,
      restSeconds: e.kind === 'bell' ? 45 : 20,
    })),
  }
}

/** Rough running time: about 3 s a rep, the rest between sets, and 15 s to get into each move. */
export function estimatedMinutes(w: CustomWorkout) {
  const seconds = liveItems(w).reduce((total, { item, e }) => {
    const sides = e.perSide ? 2 : 1
    const work = e.timed ? item.amount : item.amount * 3
    const rest = e.kind === 'bell' ? 45 : 20
    return total + 15 + item.sets * (work * sides + rest)
  }, 0)
  return Math.max(1, Math.round(seconds / 60))
}
