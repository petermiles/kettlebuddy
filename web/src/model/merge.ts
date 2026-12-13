// Merges two log.json files (this phone's and the Mac app's) so sessions, check-ins and progression from both survive.
import { decodeSettings, nearestIndex, pounds } from './kettlebell'
import { extraSlotBase } from './store'
import type { Equipment, SessionRecord, Settings, Status, StoreFile } from './types'

export interface MergeSummary {
  sessions: number
  checkIns: number
  workouts: number
}

const rank: Record<Status, number> = { missed: 0, skipped: 1, done: 2 }

/** Moves every stored weight index from `from` bells to the nearest of `to`. */
function remap(file: StoreFile, from: Equipment, to: Equipment): StoreFile {
  if (JSON.stringify(from) === JSON.stringify(to)) return file
  const r = (i: number) => nearestIndex(pounds(i, from), to)
  return {
    ...file,
    progress: Object.fromEntries(Object.entries(file.progress ?? {}).map(([id, p]) => [id, { ...p, weightIndex: r(p.weightIndex) }])),
    progressHistory: (file.progressHistory ?? []).map((e) => ({ ...e, weightIndex: r(e.weightIndex) })),
    customWorkouts: (file.customWorkouts ?? []).map((w) => ({
      ...w, items: w.items.map((i) => (i.weightIndex === undefined ? i : { ...i, weightIndex: r(i.weightIndex) })),
    })),
  }
}

const lastChange = (file: StoreFile, id: string) =>
  (file.progressHistory ?? []).filter((e) => e.exerciseID === id).reduce((t, e) => Math.max(t, Date.parse(e.date)), -Infinity)

/**
 * `local` stays the base: its records keep their slot numbers. With `useIncomingSettings`, the merged log takes the
 * other file's settings (schedule, days, bells, exclusions) but keeps this device's voice switch.
 */
export function mergeLogs(local: StoreFile, incoming: StoreFile, useIncomingSettings: boolean): { file: StoreFile; summary: MergeSummary } {
  const localSettings = decodeSettings(local.settings)
  const incomingSettings = decodeSettings(incoming.settings)
  const settings: Settings = useIncomingSettings ? { ...incomingSettings, voiceEnabled: localSettings.voiceEnabled } : localSettings
  const a = remap(local, localSettings.equipment, settings.equipment)
  const b = remap(incoming, incomingSettings.equipment, settings.equipment)
  const summary: MergeSummary = { sessions: 0, checkIns: 0, workouts: 0 }

  const records: SessionRecord[] = [...(a.records ?? [])]
  const same = (x: SessionRecord, y: SessionRecord) => x.day === y.day && x.at === y.at && x.snackID === y.snackID && x.status === y.status
  const nextExtra = (day: string) => Math.max(extraSlotBase - 1, ...records.filter((r) => r.day === day).map((r) => r.slot)) + 1
  for (const r of [...(b.records ?? [])].sort((x, y) => Date.parse(x.at) - Date.parse(y.at))) {
    if (records.some((x) => same(x, r))) continue
    if (r.slot >= extraSlotBase) {
      records.push({ ...r, slot: nextExtra(r.day) })
      summary.sessions++
      continue
    }
    const i = records.findIndex((x) => x.day === r.day && x.slot === r.slot)
    if (i < 0) {
      records.push(r)
      summary.sessions++
    } else if (records[i].status === 'done' && r.status === 'done') {
      // Both devices did this session: the second one is an extra session that day.
      records.push({ ...r, slot: nextExtra(r.day) })
      summary.sessions++
    } else if (rank[r.status] > rank[records[i].status]) {
      records[i] = r
      summary.sessions++
    }
  }
  records.sort((x, y) => Date.parse(x.at) - Date.parse(y.at))

  const checkIns = new Map((a.checkIns ?? []).map((c) => [c.day, c]))
  for (const c of b.checkIns ?? []) {
    const mine = checkIns.get(c.day)
    if (!mine || Date.parse(c.at) > Date.parse(mine.at)) {
      checkIns.set(c.day, c)
      summary.checkIns++
    }
  }

  const history = new Map([...(a.progressHistory ?? []), ...(b.progressHistory ?? [])].map((e) => [`${e.date}|${e.exerciseID}|${e.weightIndex}|${e.reps}`, e]))
  const progress = { ...b.progress, ...a.progress }
  for (const id of Object.keys(b.progress ?? {})) {
    if (!a.progress?.[id] || lastChange(b, id) > lastChange(a, id)) progress[id] = b.progress[id]
  }

  const workouts = [...(a.customWorkouts ?? [])]
  for (const w of b.customWorkouts ?? []) {
    if (workouts.some((x) => x.id === w.id)) continue
    workouts.push(w)
    summary.workouts++
  }

  const start = Math.min(Date.parse(a.startDate), Date.parse(b.startDate))
  return {
    file: {
      startDate: [a.startDate, b.startDate].find((d) => Date.parse(d) === start) ?? a.startDate,
      records,
      progress,
      checkIns: [...checkIns.values()].sort((x, y) => (x.day < y.day ? -1 : x.day > y.day ? 1 : 0)),
      settings,
      progressHistory: [...history.values()].sort((x, y) => Date.parse(x.date) - Date.parse(y.date)),
      customWorkouts: workouts,
      ...(a.reminders ? { reminders: a.reminders } : {}),
      onboardingDone: true,
    },
    summary,
  }
}

/** Rough shape check before merging a file someone picked. */
export function isLogFile(v: unknown): v is StoreFile {
  const o = v as StoreFile
  return !!o && typeof o.startDate === 'string' && !Number.isNaN(Date.parse(o.startDate)) && Array.isArray(o.records) && typeof o.progress === 'object'
}
