// Local-calendar helpers matching Foundation's Calendar.current use in the Mac app.

/** yyyy-MM-dd in local time (Store.dayKey). */
export function dayKey(d: Date) {
  const p = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`
}

/** Local midnight of the day `key` names, or undefined for a malformed key. */
export function fromDayKey(key: string): Date | undefined {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(key)
  return m ? new Date(+m[1], +m[2] - 1, +m[3]) : undefined
}

export function startOfDay(d: Date) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate())
}

export function addDays(d: Date, n: number) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n, d.getHours(), d.getMinutes(), d.getSeconds(), d.getMilliseconds())
}

/** Whole calendar days from `a` to `b` (Calendar.dateComponents([.day]) between their starts of day). */
export function daysBetween(a: Date, b: Date) {
  const ua = Date.UTC(a.getFullYear(), a.getMonth(), a.getDate())
  const ub = Date.UTC(b.getFullYear(), b.getMonth(), b.getDate())
  return Math.round((ub - ua) / 86_400_000)
}

/** Calendar weekday, 1 = Sunday … 7 = Saturday. */
export const weekday = (d: Date) => d.getDay() + 1

/** ISO 8601 without milliseconds ("2026-12-13T18:00:00Z"): Swift's .iso8601 decoder rejects fractional seconds. */
export function iso(d: Date) {
  return d.toISOString().replace(/\.\d{3}Z$/, 'Z')
}

export const minuteOfDay = (d: Date) => d.getHours() * 60 + d.getMinutes()

export function dayTitle(key: string, now = new Date()) {
  const d = fromDayKey(key)
  if (!d) return key
  const diff = daysBetween(d, now)
  if (diff === 0) return 'Today'
  if (diff === 1) return 'Yesterday'
  return d.toLocaleDateString(undefined, { weekday: 'long', month: 'long', day: 'numeric' })
}
