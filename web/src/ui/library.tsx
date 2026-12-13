// Browse every move: 3D model, photos or video, plus how-to and your current target (LibraryView in UI/MenuView.swift).
import { useState } from 'preact/hooks'
import { navigate } from '../app'
import { weightLabel } from '../model/kettlebell'
import { categoryLabel, findExercise, levelLabel, lib, muscleLabel } from '../model/library'
import { programWeek } from '../model/program'
import type { BodyMapMuscle, Exercise } from '../model/types'
import { Caps, Tag, useStore } from './kit'
import { PlateDiagram } from './plates'
import { ExerciseVisual } from './visual'

export function LibraryTab({ selected }: { selected?: string }) {
  const e = selected ? findExercise(selected) : undefined
  return e ? <Detail exercise={e} /> : <List />
}

function List() {
  const [query, setQuery] = useState('')
  const q = query.trim().toLowerCase()
  const matches = (e: Exercise) =>
    !q || e.name.toLowerCase().includes(q) || categoryLabel(e.category).toLowerCase().includes(q)
    || [...e.primary, ...e.secondary].some((m) => muscleLabel(m).toLowerCase().includes(q))
  return (
    <div class="page">
      <h1 class="title">exercises</h1>
      <input class="field" type="search" placeholder={`Search ${lib.exercises.length} moves or muscles`} value={query}
        onInput={(e) => setQuery(e.currentTarget.value)} aria-label="Search exercises" />
      {lib.categories.map((c) => {
        const moves = lib.exercises.filter((e) => e.category === c.key && matches(e))
        if (!moves.length) return null
        return (
          <section class="stack">
            <Caps>{c.label} · {moves.length}</Caps>
            <div class="card flush">
              {moves.map((e) => (
                <button type="button" class="list-row" style={{ width: '100%', border: 0, borderTop: 0, background: 'none', textAlign: 'left', cursor: 'pointer', flexDirection: 'row', alignItems: 'center' }}
                  onClick={() => navigate('exercises', e.id)}>
                  <span class="grow">{e.name}</span>
                  <Tag>{levelLabel(e.level)}</Tag>
                  <span aria-hidden="true" class="soft">›</span>
                </button>
              ))}
            </div>
          </section>
        )
      })}
    </div>
  )
}

function Detail({ exercise: e }: { exercise: Exercise }) {
  const store = useStore()
  const p = store.progressOf(e.id)
  return (
    <div class="page">
      <div><button type="button" class="key small" onClick={() => history.length > 1 ? history.back() : navigate('exercises')}>‹ exercises</button></div>
      <div class="two-col stack-lg">
        <ExerciseVisual exercise={e} />
        <div class="stack-lg">
          <h1 class="title">{e.name}</h1>
          <div class="row-wrap">
            <Tag>{levelLabel(e.level)}</Tag>
            <Tag>{categoryLabel(e.category)}</Tag>
            {e.introWeek > programWeek(store.startDate, new Date()) && <Tag>Joins your plan in week {e.introWeek}</Tag>}
          </div>
          {e.kind === 'bell' && (
            <div class="display medium" style={{ padding: '12px 14px', borderRadius: 10 }}>
              Your current target: {p.reps} {e.timed ? 's' : 'reps'} @ {weightLabel(p.weightIndex)}
            </div>
          )}
          {e.primary.length > 0 && <MuscleMap primary={e.primary} secondary={e.secondary} height={220} />}
          {e.kind === 'bell' && <PlateDiagram weightIndex={p.weightIndex} />}
          <ExerciseInfo exercise={e} />
        </div>
      </div>
    </div>
  )
}

/** How to do the move: why, setup, cues, mistakes, safety. */
export function ExerciseInfo({ exercise: e, showWhy = true }: { exercise: Exercise; showWhy?: boolean }) {
  const section = (title: string, lines: string[], mark: string) => lines.length > 0 && (
    <div class="stack" style={{ gap: 6 }}>
      <Caps tone="ink">{title}</Caps>
      {lines.map((l) => <div class="row" style={{ alignItems: 'flex-start', gap: 8 }}><span aria-hidden="true" style={{ width: 16, flex: 'none' }}>{mark}</span><span>{l}</span></div>)}
    </div>
  )
  return (
    <div class="stack-lg">
      {showWhy && <p class="soft">{e.why}</p>}
      {section('Set up', e.setup, '①')}
      {section('Do it', e.cues, '✓')}
      {section('Avoid', e.mistakes, '✕')}
      {section('Safety', e.safety, '!')}
    </div>
  )
}

/** Front and back muscle maps: main muscles in signal orange, helpers in light orange. */
export function MuscleMap({ primary, secondary, height }: { primary: string[]; secondary: string[]; height: number }) {
  const regions = (list: string[]) => new Set(list.flatMap((m) => lib.muscles.find((x) => x.key === m)?.regions ?? []))
  const strong = regions(primary)
  const light = new Set([...regions(secondary)].filter((r) => !strong.has(r)))
  const figure = (title: string, muscles: BodyMapMuscle[], canvas: number) => (
    <div class="stack" style={{ alignItems: 'center', gap: 4 }}>
      <Caps>{title}</Caps>
      <svg width={(height * 1000) / canvas} height={height} viewBox={`0 0 1000 ${canvas}`} aria-hidden="true">
        {muscles.map((m) => (
          <path
            d={m.polygons.filter((p) => p.length >= 6).map((p) => `M${p.slice(0, 2).join(',')}L${p.slice(2).join(',')}Z`).join('')}
            fill={strong.has(m.name) ? 'var(--signal)' : light.has(m.name) ? 'var(--signal-light)' : `rgba(20,20,20,${m.name === 'head' ? 0.1 : 0.14})`}
          />
        ))}
      </svg>
    </div>
  )
  return (
    <div class="stack" role="img" aria-label={`Muscles worked: ${primary.map(muscleLabel).join(', ')}${secondary.length ? `. Helping: ${secondary.map(muscleLabel).join(', ')}` : ''}`}>
      <div class="row" style={{ gap: height * 0.12, alignItems: 'flex-start' }}>
        {figure('Front', lib.bodyMap.front, lib.bodyMap.frontHeight)}
        {figure('Back', lib.bodyMap.back, lib.bodyMap.backHeight)}
      </div>
      <div class="stack small" style={{ gap: 4 }}>
        <span><Swatch color="var(--signal)" /> <b class="medium">Main</b> <span class="soft">{primary.map(muscleLabel).join(', ')}</span></span>
        {secondary.length > 0 && <span><Swatch color="var(--signal-light)" /> <b class="medium">Helping</b> <span class="soft">{secondary.map(muscleLabel).join(', ')}</span></span>}
      </div>
    </div>
  )
}

const Swatch = ({ color }: { color: string }) => (
  <span style={{ display: 'inline-block', width: 12, height: 12, borderRadius: 3, background: color, verticalAlign: '-1px' }} />
)
