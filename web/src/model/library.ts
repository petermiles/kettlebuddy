import type { Exercise, LibraryFile } from './types'

/** The exported library (Library.all and friends). Set once at startup, before anything plans a session. */
export let lib: LibraryFile
const byId = new Map<string, Exercise>()

export function initLibrary(data: LibraryFile) {
  lib = data
  byId.clear()
  for (const e of data.exercises) byId.set(e.id, e)
}

export function exercise(id: string): Exercise {
  const e = byId.get(id)
  if (!e) throw new Error(`Unknown exercise ${id}`)
  return e
}

export function findExercise(id: string): Exercise | undefined {
  return byId.get(id)
}

/** Ids the program refers to by name (Library.swing, Library.deadlift, …). */
export const ids = {
  hingeDrill: 'hinge_drill',
  deadlift: 'kb_deadlift',
  gobletSquat: 'goblet_squat',
  row: 'supported_row',
  suitcaseMarch: 'suitcase_march',
  swing: 'two_hand_swing',
  chinTuck: 'chin_tuck',
  wallAngel: 'wall_angel',
  thoracicRotation: 'thoracic_rotation',
  catCow: 'standing_cat_cow',
  upperTrapStretch: 'upper_trap_stretch',
  scapSqueeze: 'scap_squeeze',
  hipFlexorStretch: 'hip_flexor_stretch',
  quadStretch: 'quad_stretch',
  hamstringStretch: 'hamstring_stretch',
  ankleRock: 'ankle_rock',
  calfStretch: 'calf_stretch',
} as const

export function categoryLabel(key: string) {
  return lib.categories.find((c) => c.key === key)?.label ?? key
}

export function muscleLabel(key: string) {
  return lib.muscles.find((m) => m.key === key)?.label ?? key
}

export const levelLabel = (level: number) => ['', 'Beginner', 'Intermediate', 'Advanced'][level] ?? ''

export const kindLabel = (kind: string) => (kind === 'strength' ? 'Strength' : kind === 'mobility' ? 'Mobility' : 'Skill practice')
