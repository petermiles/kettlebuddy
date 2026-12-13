// Building (or editing) your own workout (UI/WorkoutBuilder.swift): pick moves, then set sets, reps and weight.
import { useState } from 'preact/hooks'
import { maxIndex, startIndex, weightLabel } from '../model/kettlebell'
import { categoryLabel, findExercise, levelLabel, lib } from '../model/library'
import { estimatedMinutes, newCustomItem } from '../model/store'
import type { CustomItem, CustomWorkout } from '../model/types'
import { Caps, Key, Stepper, Tag, useStore } from './kit'

export function Builder({ workout, close }: { workout: CustomWorkout; close: () => void }) {
  const store = useStore()
  const [draft, setDraft] = useState(workout)
  const [picking, setPicking] = useState(workout.items.length === 0)
  const [query, setQuery] = useState('')
  const canSave = draft.name.trim() !== '' && draft.items.length > 0
  const q = query.trim().toLowerCase()

  const update = (id: string, change: Partial<CustomItem>) =>
    setDraft({ ...draft, items: draft.items.map((i) => (i.id === id ? { ...i, ...change } : i)) })
  const move = (index: number, by: number) => {
    const items = [...draft.items]
    ;[items[index], items[index + by]] = [items[index + by], items[index]]
    setDraft({ ...draft, items })
  }

  return (
    <div class="layer" role="dialog" aria-label="Build a workout">
      <div class="layer-inner">
        <div class="layer-top">
          <Caps>{draft.items.length ? `${draft.items.length} move${draft.items.length === 1 ? '' : 's'} · about ${estimatedMinutes(draft)} min` : 'Your workout'}</Caps>
          <Key size="small" onClick={close}>cancel</Key>
        </div>
        <input class="field" style={{ fontSize: 22 }} placeholder="Workout name" value={draft.name} onInput={(e) => setDraft({ ...draft, name: e.currentTarget.value })} aria-label="Workout name" />

        {draft.items.map((item, index) => {
          const e = findExercise(item.exerciseID)
          return (
            <div class="card stack">
              <div class="row">
                <span class="medium grow">{e?.name ?? 'Removed exercise'}</span>
                <Key size="small" class="icon" aria-label="Move up" disabled={index === 0} onClick={() => move(index, -1)}>↑</Key>
                <Key size="small" class="icon" aria-label="Move down" disabled={index === draft.items.length - 1} onClick={() => move(index, 1)}>↓</Key>
                <Key size="small" class="icon" aria-label="Remove from workout" onClick={() => setDraft({ ...draft, items: draft.items.filter((i) => i.id !== item.id) })}>✕</Key>
              </div>
              {e && (
                <div class="row-wrap" style={{ gap: 14 }}>
                  <Stepper label="sets" value={`${item.sets} set${item.sets === 1 ? '' : 's'}`} minusDisabled={item.sets <= 1} plusDisabled={item.sets >= 10}
                    onMinus={() => update(item.id, { sets: item.sets - 1 })} onPlus={() => update(item.id, { sets: item.sets + 1 })} />
                  {e.timed ? (
                    <Stepper label="seconds" value={`${item.amount} s`} minusDisabled={item.amount <= 10} plusDisabled={item.amount >= 120}
                      onMinus={() => update(item.id, { amount: item.amount - 5 })} onPlus={() => update(item.id, { amount: item.amount + 5 })} />
                  ) : (
                    <Stepper label="reps" value={`${item.amount} reps`} minusDisabled={item.amount <= 1} plusDisabled={item.amount >= 50}
                      onMinus={() => update(item.id, { amount: item.amount - 1 })} onPlus={() => update(item.id, { amount: item.amount + 1 })} />
                  )}
                  {e.perSide && <span class="soft small">each side</span>}
                  {e.kind === 'bell' && (
                    <select class="field inline" value={item.weightIndex ?? startIndex(e.startWeight)} aria-label="Weight"
                      onChange={(ev) => update(item.id, { weightIndex: +ev.currentTarget.value })}>
                      {Array.from({ length: maxIndex() + 1 }, (_, i) => <option value={i}>{weightLabel(i)}</option>)}
                    </select>
                  )}
                </div>
              )}
            </div>
          )
        })}

        {picking ? (
          <section class="stack">
            <div class="spread">
              <h2 class="heading-sm">add moves</h2>
              {draft.items.length > 0 && <Key size="small" onClick={() => setPicking(false)}>done adding</Key>}
            </div>
            <input class="field" type="search" placeholder="Search exercises" value={query} onInput={(e) => setQuery(e.currentTarget.value)} aria-label="Search exercises" />
            {lib.categories.map((c) => {
              const matches = lib.exercises.filter((e) => e.category === c.key && (!q || e.name.toLowerCase().includes(q)))
                .sort((a, b) => a.level - b.level || (a.name < b.name ? -1 : 1))
              if (!matches.length) return null
              return (
                <div class="stack">
                  <Caps>{categoryLabel(c.key)}</Caps>
                  <div class="card flush">
                    {matches.map((e) => {
                      const added = draft.items.some((i) => i.exerciseID === e.id)
                      return (
                        <div class="list-row" style={{ flexDirection: 'row', alignItems: 'center' }}>
                          <span class="grow">{e.name}</span>
                          <Tag>{levelLabel(e.level)}</Tag>
                          <Key size="small" class="icon" disabled={added} aria-label={added ? `${e.name} is in your workout` : `Add ${e.name}`}
                            onClick={() => setDraft({ ...draft, items: [...draft.items, newCustomItem(e.id, store.progress)] })}>
                            {added ? '✓' : '+'}
                          </Key>
                        </div>
                      )
                    })}
                  </div>
                </div>
              )
            })}
          </section>
        ) : <Key wide onClick={() => setPicking(true)}>+ add moves</Key>}

        <div class="layer-foot">
          <Key tone="signal" size="big" wide disabled={!canSave} onClick={() => {
            store.saveCustomWorkout({ ...draft, name: draft.name.trim() })
            close()
          }}>save</Key>
          {!canSave && <p class="soft tiny center">Give it a name and at least one move.</p>}
        </div>
      </div>
    </div>
  )
}
