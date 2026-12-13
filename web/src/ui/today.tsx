import { useState } from 'preact/hooks'
import { useActions } from '../app'
import { checkInSummary } from '../model/checkin'
import { dayKey, minuteOfDay } from '../model/dates'
import { timeText, weightLabel } from '../model/kettlebell'
import { exercise, kindLabel, lib } from '../model/library'
import { amountText, feedbackSummary, fundamentalsWeeks, programWeek, ratingLabels } from '../model/program'
import { estimatedMinutes, extraSlotBase } from '../model/store'
import type { CustomWorkout, SessionRecord, Slot } from '../model/types'
import { HistoryRow } from './history'
import { Caps, Key, StatusLabel, Tag, useStore } from './kit'
import { newID } from '../model/store'

export function TodayTab() {
  const store = useStore()
  const actions = useActions()
  const now = new Date()
  const plan = store.plan(now)
  const day = dayKey(now)
  const week = programWeek(store.startDate, now)
  const checkIn = store.checkIn(now)
  const streak = store.streak(now)
  const next = plan.slots.find((s) => !store.record(day, s.index))
  const [open, setOpen] = useState<Set<number>>(() => new Set(next ? [next.index] : []))
  const [confirmDelete, setConfirmDelete] = useState<string | null>(null)
  const extras = store.records.filter((r) => r.day === day && r.slot >= extraSlotBase)
  const wait = next ? next.minute - minuteOfDay(now) : 0

  const toggle = (i: number) => {
    const s = new Set(open)
    if (s.has(i)) s.delete(i)
    else s.add(i)
    setOpen(s)
  }

  return (
    <div class="page">
      <header class="spread" style={{ alignItems: 'flex-start' }}>
        <div class="stack" style={{ gap: 4 }}>
          <h1 class="title">{now.toLocaleDateString(undefined, { weekday: 'long', month: 'long', day: 'numeric' })}</h1>
          <Caps>Week {week} · {week <= fundamentalsWeeks ? 'Fundamentals' : 'Swings unlocked'}</Caps>
        </div>
        <div class="display row" style={{ padding: '10px 14px', borderRadius: 12, gap: 8, whiteSpace: 'nowrap', flex: 'none' }}>
          <span aria-hidden="true" style={{ color: streak > 0 ? 'var(--signal)' : 'var(--screen-soft)' }}>●</span>
          <span class="medium small mono">{streak > 0 ? `${streak} day streak` : 'start a streak'}</span>
        </div>
      </header>

      {plan.slots.length > 0 && (
        <section class="display stack" aria-label="Next session">
          {next ? (
            <>
              <Caps tone="screen">{wait <= 0 ? 'Due now' : `Next · ${timeText(next.minute)}`}</Caps>
              <div style={{ fontSize: 30, fontWeight: 300, lineHeight: 1.15 }}>{next.session.title.toLowerCase()}</div>
              <div class="small" style={{ color: 'var(--screen-soft)' }}>
                {kindLabel(next.session.kind)} · {next.session.items.length} move{next.session.items.length === 1 ? '' : 's'}
                {wait > 0 ? ` · in ${relative(wait)}` : ''}
              </div>
              <Key tone="signal" size="big" wide onClick={() => actions.startSlot(next, day)}>start now</Key>
            </>
          ) : (
            <>
              <Caps tone="screen">Today</Caps>
              <div style={{ fontSize: 28, fontWeight: 300 }}>every session is logged. nice.</div>
            </>
          )}
        </section>
      )}

      <section class="card stack" aria-label="Check-in">
        <Caps>How you're feeling</Caps>
        <p>{checkIn ? checkInSummary(checkIn) : 'No check-in yet today.'}</p>
        {plan.notes.length > 0 && <ul class="bullets small medium">{plan.notes.map((n) => <li>{n}</li>)}</ul>}
        <div><Key size="small" onClick={actions.updateCheckIn}>{checkIn ? 'update check-in' : 'check in'}</Key></div>
      </section>

      <section class="stack">
        <h2 class="heading">today's sessions</h2>
        {plan.slots.length === 0 ? (
          <p class="soft">No sessions today. Change your training days in Plan.</p>
        ) : (
          <div class="card flush">
            {plan.slots.map((slot) => (
              <SessionRow
                slot={slot} record={store.record(day, slot.index)} isNext={slot.index === next?.index}
                open={open.has(slot.index)} toggle={() => toggle(slot.index)} start={() => actions.startSlot(slot, day)}
              />
            ))}
          </div>
        )}
      </section>

      {extras.length > 0 && (
        <section class="stack">
          <h2 class="heading">extra sessions today</h2>
          {extras.map((r) => <HistoryRow record={r} />)}
        </section>
      )}

      <section class="stack">
        <h2 class="heading">start a workout now</h2>
        <div class="stack">
          {lib.workouts.map((w) => (
            <button type="button" class="key wide" style={{ justifyContent: 'space-between', textAlign: 'left', padding: '12px 16px 15px', textTransform: 'none', whiteSpace: 'normal' }} onClick={() => actions.startWorkout(w)}>
              <span class="stack" style={{ gap: 2 }}>
                <span style={{ textTransform: 'lowercase' }}>{w.title}</span>
                <span class="soft tiny" style={{ fontWeight: 300 }}>{w.blurb}</span>
              </span>
              <span aria-hidden="true">▶</span>
            </button>
          ))}
        </div>
      </section>

      <section class="stack">
        <h2 class="heading">your workouts</h2>
        {store.customWorkouts.map((w) => (
          <CustomCard
            workout={w} confirming={confirmDelete === w.id}
            onDelete={() => (confirmDelete === w.id ? (store.deleteCustomWorkout(w.id), setConfirmDelete(null)) : setConfirmDelete(w.id))}
            onCancelDelete={() => setConfirmDelete(null)}
          />
        ))}
        <Key wide onClick={() => actions.openBuilder({ id: newID(), name: '', items: [] })}>+ build a workout</Key>
      </section>
    </div>
  )
}

function relative(minutes: number) {
  if (minutes < 60) return `${minutes} min`
  const h = Math.floor(minutes / 60)
  const m = minutes % 60
  return m ? `${h} h ${m} min` : `${h} h`
}

function SessionRow({ slot, record, isNext, open, toggle, start }: {
  slot: Slot
  record?: SessionRecord
  isNext: boolean
  open: boolean
  toggle: () => void
  start: () => void
}) {
  return (
    <div class="list-row">
      <div class="row">
        <div class="grow stack" style={{ gap: 2 }}>
          <span class="medium">{slot.session.title}</span>
          <span class="row-wrap" style={{ gap: 8 }}>
            <span class="slot-time small">{timeText(slot.minute)}</span>
            <Tag>{kindLabel(slot.session.kind)}</Tag>
            {record && <StatusLabel status={record.status} />}
          </span>
        </div>
        <Key size="small" tone={isNext ? 'signal' : 'plain'} onClick={start}>
          {!record ? 'start' : record.status === 'done' ? 'redo' : 'do it'}
        </Key>
        <Key size="small" class="icon" onClick={toggle} aria-expanded={open} aria-label={open ? 'Hide details' : 'Show details'}>{open ? '▴' : '▾'}</Key>
      </div>
      {open && (
        <div class="stack small" style={{ gap: 4, paddingLeft: 2 }}>
          {slot.session.items.map((i) => (
            <div class="spread">
              <span>{exercise(i.exerciseID).name}</span>
              <span class="soft mono" style={{ textAlign: 'right' }}>
                {amountText(i)}{i.weightIndex !== undefined && <span class="medium" style={{ color: 'var(--ink)' }}> @ {weightLabel(i.weightIndex)}</span>}
              </span>
            </div>
          ))}
          {record?.reason && <span class="soft">Skipped: {record.reason}</span>}
          {record?.rating && <span class="soft">Felt: {ratingLabels[record.rating]}</span>}
          {(record?.feedback ?? []).map((f) => <span class="soft">{feedbackSummary(f)}</span>)}
        </div>
      )}
    </div>
  )
}

function CustomCard({ workout, confirming, onDelete, onCancelDelete }: {
  workout: CustomWorkout
  confirming: boolean
  onDelete: () => void
  onCancelDelete: () => void
}) {
  const actions = useActions()
  const moves = workout.items.filter((i) => lib.exercises.some((e) => e.id === i.exerciseID)).length
  return (
    <div class="card stack">
      <div class="medium">{workout.name}</div>
      <Caps>{moves} move{moves === 1 ? '' : 's'} · about {estimatedMinutes(workout)} min</Caps>
      <div class="row-wrap">
        <Key size="small" tone="signal" disabled={!moves} onClick={() => actions.startCustom(workout)}>▶ start</Key>
        <Key size="small" onClick={() => actions.openBuilder(structuredClone(workout))}>edit</Key>
        <span class="grow" />
        {confirming && <Key size="small" onClick={onCancelDelete}>keep</Key>}
        <Key size="small" onClick={onDelete} aria-label={`Delete ${workout.name}`}>{confirming ? 'delete for good' : 'delete'}</Key>
      </div>
    </div>
  )
}
