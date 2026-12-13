// Which plates the adjustable bell should carry, or which of your bells to pick up (UI/PlateDiagram.swift).
import { isAdjustable, weightLabel, weights } from '../model/kettlebell'
import { lib } from '../model/library'

export function PlateDiagram({ weightIndex, compact }: { weightIndex: number; compact?: boolean }) {
  if (!isAdjustable()) return <SeparateBells weightIndex={weightIndex} compact={compact} />
  const plates = lib.kettlebell.platesLb
  const h = compact ? 15 : 19
  return (
    <div class="stack" style={{ gap: compact ? 6 : 10 }}>
      {!compact && <div style={{ fontSize: 22, fontWeight: 300 }}>set the dial to {weightLabel(weightIndex)}</div>}
      <div class="row" style={{ alignItems: 'flex-start', gap: 18 }}>
        <svg width={compact ? 96 : 150} style={{ flex: 'none' }} viewBox={`0 0 150 ${84 + plates.length * (h + 3) + 12}`} role="img"
          aria-label={`${weightIndex} of ${plates.length} plates on the bell, ${weightLabel(weightIndex)}`}>
          <path d="M33 58 V34 a22 22 0 0 1 22 -22 h40 a22 22 0 0 1 22 22 V58" fill="none" stroke="var(--ink)" stroke-width="9" />
          <rect x="15" y="62" width="120" height="12" rx="6" fill="var(--ink)" />
          {plates.map((lb, i) => {
            const on = i < weightIndex
            const w = 140 - Math.abs(i - 2) * 6
            const y = 78 + i * (h + 3)
            return (
              <g>
                <rect x={75 - w / 2} y={y} width={w} height={h} rx={h / 2} fill={on ? 'var(--signal)' : 'none'}
                  stroke={on ? 'var(--ink)' : 'var(--soft)'} stroke-width={on ? 1 : 1.5} stroke-dasharray={on ? undefined : '4 3'} />
                <text x="75" y={y + h / 2 + 4} text-anchor="middle" font-size="12" font-weight="600" fill={on ? 'var(--ink)' : 'var(--soft)'}>{lb} lb</text>
              </g>
            )
          })}
          <rect x="20" y={78 + plates.length * (h + 3) + 2} width="110" height="8" rx="4" fill="var(--soft)" />
        </svg>
        {!compact && (
          <div class="stack small" style={{ gap: 8, maxWidth: 240 }}>
            <span><span style={{ color: 'var(--signal)' }}>●</span> Orange plates lift with the bell</span>
            <span class="soft">◌ Dashed plates stay in the base</span>
            <span class="soft tiny">Frame alone is {weightLabel(0)}. Check the dial clicks fully into place before you lift.</span>
          </div>
        )}
      </div>
    </div>
  )
}

function SeparateBells({ weightIndex, compact }: { weightIndex: number; compact?: boolean }) {
  const all = weights()
  const pick = Math.min(Math.max(weightIndex, 0), all.length - 1)
  const heaviest = all[all.length - 1] ?? 1
  const shown = compact ? [pick] : all.map((_, i) => i)
  return (
    <div class="stack" style={{ gap: compact ? 6 : 10 }}>
      {!compact && <div style={{ fontSize: 22, fontWeight: 300 }}>use your {weightLabel(pick)} bell</div>}
      <div class="row" style={{ alignItems: 'flex-end', gap: 12, flexWrap: 'wrap' }}>
        {shown.map((i) => (
          <div class="stack" style={{ alignItems: 'center', gap: 4 }}>
            <BellIcon size={22 + (34 * all[i]) / heaviest} color={i === pick ? 'var(--signal)' : 'var(--hair)'} />
            <span class="tiny" style={{ fontWeight: i === pick ? 600 : 400, color: i === pick ? 'var(--ink)' : 'var(--soft)' }}>{weightLabel(i)}</span>
          </div>
        ))}
      </div>
    </div>
  )
}

/** A plain kettlebell silhouette: a ball under a handle. */
export function BellIcon({ size, color }: { size: number; color: string }) {
  return (
    <svg width={size} height={size * 1.36} viewBox="0 0 100 136" aria-hidden="true">
      <rect x="22" y="5.5" width="56" height="42" rx="20" fill="none" stroke={color} stroke-width="11" />
      <circle cx="50" cy="86" r="50" fill={color} />
    </svg>
  )
}
