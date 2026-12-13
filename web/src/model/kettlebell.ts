import { lib } from './library'
import type { Equipment, Settings, Unit } from './types'

// Program.settings: the store sets it on load and whenever settings change; planning and weights read it.
export let settings: Settings = defaultSettings()

export function setProgramSettings(s: Settings) {
  settings = s
}

export function defaultSettings(): Settings {
  return {
    startMinute: 9 * 60,
    endMinute: 17 * 60,
    intervalMinutes: 60,
    scheduleMode: 'repeating',
    exactTimes: [9 * 60 + 30, 11 * 60, 14 * 60, 16 * 60],
    trainingDays: [2, 3, 4, 5, 6],
    mobilityOnlyWeekday: 4,
    reminderStyle: 'notifyThenWindow',
    graceMinutes: 5,
    voiceEnabled: true,
    excluded: [],
    equipment: { kind: 'adjustable', unit: 'lb', bells: [] },
  }
}

/** Settings.init(from:): missing keys keep their defaults, and logs from before minutes use whole hours. */
export function decodeSettings(raw: unknown): Settings {
  const d = defaultSettings()
  const o = (raw ?? {}) as Record<string, unknown>
  const num = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) ? v : undefined)
  const nums = (v: unknown) => (Array.isArray(v) ? [...new Set(v.filter((x): x is number => num(x) !== undefined))] : undefined)
  const hours = (v: unknown) => (num(v) === undefined ? undefined : (v as number) * 60)
  const e = o.equipment as Partial<Equipment> | undefined
  const reminder = d.reminderStyle
  return {
    startMinute: num(o.startMinute) ?? hours(o.startHour) ?? d.startMinute,
    endMinute: num(o.endMinute) ?? hours(o.endHour) ?? d.endMinute,
    intervalMinutes: num(o.intervalMinutes) ?? d.intervalMinutes,
    scheduleMode: o.scheduleMode === 'exactTimes' ? 'exactTimes' : 'repeating',
    exactTimes: nums(o.exactTimes) ?? d.exactTimes,
    trainingDays: nums(o.trainingDays) ?? d.trainingDays,
    mobilityOnlyWeekday: num(o.mobilityOnlyWeekday) ?? d.mobilityOnlyWeekday,
    reminderStyle: o.reminderStyle === 'notifyOnly' || o.reminderStyle === 'window' ? o.reminderStyle : reminder,
    graceMinutes: num(o.graceMinutes) ?? d.graceMinutes,
    pausedUntil: typeof o.pausedUntil === 'string' ? o.pausedUntil : undefined,
    voiceEnabled: typeof o.voiceEnabled === 'boolean' ? o.voiceEnabled : d.voiceEnabled,
    voiceID: typeof o.voiceID === 'string' ? o.voiceID : undefined,
    excluded: Array.isArray(o.excluded) ? [...new Set(o.excluded.filter((x): x is string => typeof x === 'string'))] : [],
    equipment: e && (e.kind === 'adjustable' || e.kind === 'separate')
      ? { kind: e.kind, unit: e.unit === 'kg' ? 'kg' : 'lb', bells: nums(e.bells) ?? [] }
      : d.equipment,
  }
}

export const intervals = [30, 45, 60, 90, 120, 180]
const maxSlots = 24

/** Reminder times for a training day, in minutes after midnight. */
export function slotTimes(s: Settings = settings): number[] {
  if (s.scheduleMode === 'exactTimes') return [...new Set(s.exactTimes)].sort((a, b) => a - b).slice(0, maxSlots)
  if (s.endMinute <= s.startMinute) return [s.startMinute]
  const out: number[] = []
  for (let m = s.startMinute; m < s.endMinute && out.length < maxSlots; m += Math.max(s.intervalMinutes, 15)) out.push(m)
  return out
}

export const weekdayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']

/** "9:30 AM" for 570 minutes after midnight. */
export function timeText(minute: number) {
  const h = Math.floor(minute / 60) % 24
  const m = minute % 60
  const h12 = h % 12 === 0 ? 12 : h % 12
  return `${h12}:${String(m).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`
}

/** "45 min", "1 h", "1.5 h". */
export function duration(minutes: number) {
  if (minutes < 60) return `${minutes} min`
  const h = minutes / 60
  return Number.isInteger(h) ? `${h} h` : `${h.toFixed(1)} h`
}

/** Switches the unit, converting your bells to the nearest half unit (Equipment.convert). */
export function convertEquipment(e: Equipment, unit: Unit): Equipment {
  if (unit === e.unit) return e
  const factor = unit === 'kg' ? 1 / 2.20462 : 2.20462
  return { ...e, unit, bells: e.bells.map((b) => Math.round(b * factor * 2) / 2) }
}

// Kettlebell: weight indexes are positions in `weights(equipment)`, lightest first.

/** True when you use the adjustable bell (also while the separate-bell list is still empty). */
export const isAdjustable = (e: Equipment = settings.equipment) => e.kind === 'adjustable' || e.bells.length === 0

export const unit = (): Unit => (isAdjustable() ? 'lb' : settings.equipment.unit)

export function weights(e: Equipment = settings.equipment): number[] {
  return isAdjustable(e) ? lib.kettlebell.dialLb : [...new Set(e.bells)].sort((a, b) => a - b)
}

export const maxIndex = () => weights().length - 1

const clampIndex = (i: number, count: number) => Math.min(Math.max(i, 0), count - 1)

export function weight(i: number) {
  const s = weights()
  return s[clampIndex(i, s.length)]
}

/** Weight at `i` in pounds, for any equipment. */
export function pounds(i: number, e: Equipment) {
  const s = weights(e)
  const w = s[clampIndex(i, s.length)]
  return isAdjustable(e) || e.unit === 'lb' ? w : w * 2.20462
}

export function formatWeight(w: number, u: Unit = unit()) {
  return `${Number.isInteger(w) ? w : w.toFixed(1)} ${u}`
}

export const weightLabel = (i: number) => formatWeight(weight(i))

/** The index in `e` whose weight is closest to `lb` pounds (the lighter one on a tie). */
export function nearestIndex(lb: number, e: Equipment = settings.equipment) {
  let best = 0
  let bestDistance = Infinity
  weights(e).forEach((_, i) => {
    const d = Math.abs(pounds(i, e) - lb)
    if (d < bestDistance) {
      best = i
      bestDistance = d
    }
  })
  return best
}

/** Exercises give their starting weight as a Yes4All dial position; this is the nearest bell you own. */
export function startIndex(dialIndex: number) {
  const dial = lib.kettlebell.dialLb
  return nearestIndex(dial[clampIndex(dialIndex, dial.length)])
}

/** What to do before a move at `i`: set the dial, or pick up one of your bells. */
export function setUpText(i: number, next = false) {
  const text = `${next ? 'Next: ' : ''}${isAdjustable() ? 'change the dial to' : 'grab the'} ${weightLabel(i)}${isAdjustable() ? '' : ' bell'}`
  return text[0].toUpperCase() + text.slice(1)
}
