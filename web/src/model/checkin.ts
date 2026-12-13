import { lib } from './library'
import type { CheckIn, Side } from './types'

export const painLevels = ['None', 'Mild', 'Moderate', 'Severe']
export const energyLabels = { good: 'Good', okay: 'Okay', low: 'Low / tired' } as const
export const sides: Side[] = ['left', 'right']

export const painKey = (area: string, side: Side) => `${area}.${side}`

/** Pain on one side (an old both-sides entry counts for each), or the worse side without `side`. */
export function painLevel(c: CheckIn, area: string, side?: Side): number {
  if (!side) return Math.max(painLevel(c, area, 'left'), painLevel(c, area, 'right'))
  return Math.max(c.pain[area] ?? 0, c.pain[painKey(area, side)] ?? 0)
}

/** CheckIn.setLevel: an old both-sides entry splits first, so the other side keeps its level. */
export function setPainLevel(c: CheckIn, area: string, side: Side, level: number): CheckIn {
  const pain = { ...c.pain }
  const both = pain[area]
  if (both !== undefined) {
    delete pain[area]
    for (const s of sides) pain[painKey(area, s)] = both
  }
  if (level === 0) delete pain[painKey(area, side)]
  else pain[painKey(area, side)] = level
  return { ...c, pain }
}

export function areaLabel(area: string, side?: Side) {
  const a = lib.painAreas.find((p) => p.key === area)
  if (!a) return area
  return side ? a[side] : a.label
}

/** "left knee", or "knees" when both sides hurt. */
export function place(c: CheckIn, area: string) {
  const l = painLevel(c, area, 'left')
  const r = painLevel(c, area, 'right')
  if (Math.min(l, r) > 0 || l === r) return areaLabel(area).toLowerCase()
  return areaLabel(area, l > r ? 'left' : 'right').toLowerCase()
}

export function checkInSummary(c: CheckIn) {
  const parts: string[] = []
  for (const { key } of lib.painAreas) {
    const l = painLevel(c, key, 'left')
    const r = painLevel(c, key, 'right')
    if (l === r) {
      if (l > 0) parts.push(`${areaLabel(key).toLowerCase()} (${painLevels[l].toLowerCase()})`)
      continue
    }
    for (const [side, lvl] of [['left', l], ['right', r]] as const) {
      if (lvl > 0) parts.push(`${areaLabel(key, side).toLowerCase()} (${painLevels[lvl].toLowerCase()})`)
    }
  }
  const pain = parts.length ? parts.join(', ') : 'no pain'
  return `Energy ${energyLabels[c.energy].toLowerCase()}, ${pain}${c.nerve ? ', sharp or nerve-like pain' : ''}`
}
