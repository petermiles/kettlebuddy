import type { ButtonHTMLAttributes, ComponentChildren } from 'preact'
import { createContext } from 'preact'
import { useContext, useEffect, useState } from 'preact/hooks'
import { painLevels } from '../model/checkin'
import type { Store } from '../model/store'
import type { Status } from '../model/types'

export const StoreContext = createContext<Store>(null!)

/** The store, re-rendering the caller on every change. */
export function useStore() {
  const store = useContext(StoreContext)
  const [, setVersion] = useState(0)
  useEffect(() => store.subscribe(() => setVersion((n) => n + 1)), [store])
  return store
}

type KeyProps = ButtonHTMLAttributes & {
  tone?: 'plain' | 'signal' | 'ink'
  size?: 'small' | 'big'
  wide?: boolean
  disabled?: boolean
  selected?: boolean
}

/** A hardware key. `selected` keys are the signal key with a check mark, so selection never rests on colour alone. */
export function Key({ tone = 'plain', size, wide, selected, class: cls, children, ...rest }: KeyProps) {
  const t = selected ? 'signal' : tone
  return (
    <button
      type="button"
      class={['key', t !== 'plain' && t, size, wide && 'wide', cls].filter(Boolean).join(' ')}
      aria-pressed={selected === undefined ? undefined : selected}
      {...rest}
    >
      {selected && <span class="check" aria-hidden="true">✓</span>}
      {children}
    </button>
  )
}

export const Caps = ({ children, tone }: { children: ComponentChildren; tone?: 'ink' | 'screen' }) => (
  <div class={`caps${tone ? ` ${tone}` : ''}`}>{children}</div>
)

export const Tag = ({ children }: { children: ComponentChildren }) => <span class="tag">{children}</span>

export function StatusLabel({ status }: { status: Status }) {
  const text = { done: '✓ done', skipped: '↷ skipped', missed: '– missed' }[status]
  return <span class={`status ${status}`}>{text}</span>
}

export function Segmented<T extends string | number>({ value, options, onChange, label }: {
  value: T
  options: [T, string][]
  onChange: (v: T) => void
  label: string
}) {
  return (
    <div class="segmented" role="group" aria-label={label}>
      {options.map(([v, text]) => (
        <button type="button" aria-pressed={v === value} onClick={() => onChange(v)}>{text}</button>
      ))}
    </div>
  )
}

export function Stepper({ label, value, onMinus, onPlus, minusDisabled, plusDisabled }: {
  label: string
  value: string
  onMinus: () => void
  onPlus: () => void
  minusDisabled?: boolean
  plusDisabled?: boolean
}) {
  return (
    <div class="stepper" role="group" aria-label={label}>
      <Key size="small" class="icon" aria-label={`Less ${label}`} onClick={onMinus} disabled={minusDisabled}>−</Key>
      <span class="value mono">{value}</span>
      <Key size="small" class="icon" aria-label={`More ${label}`} onClick={onPlus} disabled={plusDisabled}>+</Key>
    </div>
  )
}

export const painColors = ['rgba(20,20,20,0.07)', 'var(--pain-1)', 'var(--pain-2)', 'var(--pain-3)']

/** A pain level as a coloured disc with its numeral, so the level reads without colour. */
export function LevelBadge({ level, size = 20 }: { level: number; size?: number }) {
  return (
    <span
      class={`badge${level >= 3 ? ' l3' : ''}`}
      style={{ width: size, height: size, background: painColors[Math.min(Math.max(level, 0), 3)], fontSize: size * 0.62 }}
      aria-label={painLevels[level]}
    >
      {level}
    </span>
  )
}

/** Circular countdown with the seconds left in the centre, drawn for a display panel. */
export function CountdownRing({ fraction, seconds, tint, size }: { fraction: number; seconds: number; tint: string; size: number }) {
  const line = size * 0.07
  const r = (size - line) / 2
  const c = 2 * Math.PI * r
  return (
    <div class="ring" style={{ width: size, height: size }}>
      <svg width={size} height={size} aria-hidden="true">
        <circle cx={size / 2} cy={size / 2} r={r} fill="none" stroke="var(--screen-rule)" stroke-width={line} />
        <circle
          cx={size / 2} cy={size / 2} r={r} fill="none" stroke={tint} stroke-width={line} stroke-linecap="round"
          stroke-dasharray={c} stroke-dashoffset={c * (1 - Math.min(Math.max(fraction, 0), 1))}
          style={{ transition: 'stroke-dashoffset 0.25s linear' }}
        />
      </svg>
      <div class="num" style={{ fontSize: size * 0.4 }}>{seconds}</div>
    </div>
  )
}

/** Brief message at the bottom of the screen. */
let showToast: (text: string) => void = () => {}
export const toast = (text: string) => showToast(text)

export function Toaster() {
  const [text, set] = useState<string | null>(null)
  useEffect(() => {
    let timer = 0
    showToast = (t) => {
      set(t)
      clearTimeout(timer)
      timer = window.setTimeout(() => set(null), 3200)
    }
  }, [])
  return text ? <div class="toast" role="status">{text}</div> : null
}
