// The Mac app's log.json, field for field (Sources/KettlebellCoach/Model/Store.swift and friends), so a file moves
// between the two apps unchanged. Dates are ISO 8601 strings without fractional seconds, as Swift's .iso8601 writes them.

export type Side = 'left' | 'right'
export type Energy = 'good' | 'okay' | 'low'
export type SessionKind = 'strength' | 'mobility' | 'skill'
export type Status = 'done' | 'skipped' | 'missed'
export type Rating = 'tooEasy' | 'right' | 'tooHard'
export type Change = 'weight' | 'reps' | 'both'
export type ExerciseKind = 'bell' | 'bodyweight' | 'mobility'
export type Unit = 'lb' | 'kg'

export interface Equipment {
  kind: 'adjustable' | 'separate'
  unit: Unit
  bells: number[]
}

export interface Settings {
  startMinute: number
  endMinute: number
  intervalMinutes: number
  scheduleMode: 'repeating' | 'exactTimes'
  exactTimes: number[]
  /** Calendar weekdays with sessions, 1 = Sunday … 7 = Saturday. */
  trainingDays: number[]
  mobilityOnlyWeekday: number
  reminderStyle: 'notifyThenWindow' | 'notifyOnly' | 'window'
  graceMinutes: number
  pausedUntil?: string
  voiceEnabled: boolean
  voiceID?: string
  excluded: string[]
  equipment: Equipment
}

export interface ExerciseProgress {
  weightIndex: number
  reps: number
}

export interface MoveFeedback {
  exerciseID: string
  rating: Rating
  change?: Change
}

export interface SessionRecord {
  day: string
  slot: number
  /** The session id, under its original key. */
  snackID: string
  title: string
  kind: SessionKind
  status: Status
  reason?: string
  rating?: Rating
  feedback?: MoveFeedback[]
  swingReps: number
  minutes: number
  items?: string[]
  at: string
}

export interface CheckIn {
  day: string
  energy: Energy
  /** 1 mild, 2 moderate, 3 severe, keyed "area.side" (or a bare area for both sides in old check-ins). */
  pain: Record<string, number>
  nerve: boolean
  note: string
  at: string
}

export interface ProgressEntry {
  date: string
  exerciseID: string
  weightIndex: number
  reps: number
}

export interface CustomItem {
  id: string
  exerciseID: string
  sets: number
  amount: number
  weightIndex?: number
}

export interface CustomWorkout {
  id: string
  name: string
  items: CustomItem[]
}

export interface ReminderState {
  promptedAt?: string
  windowOpened: boolean
  snoozes: number
  snoozedUntil?: string
}

export interface StoreFile {
  startDate: string
  records: SessionRecord[]
  progress: Record<string, ExerciseProgress>
  checkIns?: CheckIn[]
  settings?: Settings
  progressHistory?: ProgressEntry[]
  customWorkouts?: CustomWorkout[]
  reminders?: Record<string, ReminderState>
  onboardingDone?: boolean
}

/** One exercise inside a session. Exactly one of `reps` or `seconds` is set. */
export interface SessionItem {
  exerciseID: string
  sets: number
  reps?: number
  seconds?: number
  perSide: boolean
  onlySide?: Side
  extraSide?: Side
  weightIndex?: number
  restSeconds: number
}

export interface Session {
  id: string
  title: string
  kind: SessionKind
  items: SessionItem[]
}

export interface Slot {
  index: number
  /** Minutes after midnight. */
  minute: number
  session: Session
}

export interface DayPlan {
  slots: Slot[]
  notes: string[]
}

// library.json, written by `KettlebellCoach --export-web` (Sources/KettlebellCoach/Tools/WebExport.swift).

export interface Exercise {
  id: string
  name: string
  kind: ExerciseKind
  why: string
  setup: string[]
  cues: string[]
  mistakes: string[]
  safety: string[]
  focus: string[]
  startWeight: number
  repRange: [number, number]
  repStep: number
  category: string
  level: number
  primary: string[]
  secondary: string[]
  introWeek: number
  perSide: boolean
  timed: boolean
  /** Pain areas its main and helping muscles load (Tailor.areas(forMuscles:)). */
  muscleAreas: string[]
  video?: string
  photos?: string
}

export interface BodyMapMuscle {
  name: string
  area?: string
  polygons: number[][]
}

export interface LibraryFile {
  exercises: Exercise[]
  categories: { key: string; label: string }[]
  muscles: { key: string; label: string; regions: string[] }[]
  painAreas: { key: string; label: string; left: string; right: string }[]
  bodyMap: { front: BodyMapMuscle[]; back: BodyMapMuscle[]; frontHeight: number; backHeight: number }
  kettlebell: { frameLb: number; platesLb: number[]; dialLb: number[]; commonSizes: Record<Unit, number[]> }
  workouts: { id: string; title: string; blurb: string; codes: string[] }[]
  tailor: { loads: Record<string, string[]>; helps: Record<string, string[]> }
}
