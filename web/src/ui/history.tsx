// Every logged session, newest day first (UI/HistoryView.swift). Any scheduled session can be done again from here.
import { useState } from 'preact/hooks'
import { useActions } from '../app'
import { checkInSummary } from '../model/checkin'
import { dayTitle, fromDayKey } from '../model/dates'
import { timeText } from '../model/kettlebell'
import { feedbackSummary, itemLines, ratingLabels } from '../model/program'
import { extraSlotBase } from '../model/store'
import type { SessionRecord, Slot } from '../model/types'
import { Caps, Key, Segmented, StatusLabel, Tag, useStore } from './kit'

type Filter = 'all' | 'done' | 'notDone'

export function HistoryTab() {
  const store = useStore()
  const actions = useActions()
  const [filter, setFilter] = useState<Filter>('all')
  const shown = store.records.filter((r) => filter === 'all' || (filter === 'done') === (r.status === 'done'))
  const days = [...new Set(shown.map((r) => r.day))].sort().reverse()

  return (
    <div class="page">
      <div class="spread">
        <h1 class="title">history</h1>
        <Segmented label="Show" value={filter} options={[['all', 'all'], ['done', 'done'], ['notDone', 'not done']]} onChange={setFilter} />
      </div>
      {days.length === 0 && <p class="soft">Nothing logged yet. Finished and skipped sessions show up here.</p>}
      {days.map((day) => {
        const records = shown.filter((r) => r.day === day).sort((a, b) => Date.parse(a.at) - Date.parse(b.at))
        const done = records.filter((r) => r.status === 'done')
        const date = fromDayKey(day)
        // That day's planned sessions, to redo them and to list what older records didn't save.
        const plan = date ? store.plan(date).slots : []
        const checkIn = store.checkIns.findLast((c) => c.day === day)
        return (
          <section class="stack">
            <div class="stack" style={{ gap: 2 }}>
              <h2 class="heading">{dayTitle(day)}</h2>
              <Caps>{done.length} done · {done.reduce((t, r) => t + r.minutes, 0)} min · {done.reduce((t, r) => t + r.swingReps, 0)} swings</Caps>
              {checkIn && <span class="soft tiny">{checkInSummary(checkIn)}</span>}
            </div>
            {records.map((r) => {
              const planned = r.slot < extraSlotBase ? plan.find((s) => s.index === r.slot) : undefined
              return <HistoryRow record={r} planned={planned} redo={planned && (() => actions.startSlot(planned, day))} />
            })}
          </section>
        )
      })}
    </div>
  )
}

/** One logged session: time, title, status, and (opened) its exercises, rating or skip reason. */
export function HistoryRow({ record, planned, redo }: { record: SessionRecord; planned?: Slot; redo?: () => void }) {
  const [open, setOpen] = useState(false)
  const extra = record.slot >= extraSlotBase
  const time = extra ? new Date(record.at).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' }) : planned ? timeText(planned.minute) : ''
  const items = record.items ?? (planned ? itemLines(planned.session) : [])
  return (
    <div class="card stack" style={{ padding: 14 }}>
      <div class="row">
        <div class="grow stack" style={{ gap: 2 }}>
          <span class="medium">{record.title}</span>
          <span class="row-wrap" style={{ gap: 8 }}>
            {time && <span class="slot-time small">{time}</span>}
            {extra && <Tag>Extra</Tag>}
            <StatusLabel status={record.status} />
          </span>
        </div>
        {redo && <Key size="small" onClick={redo}>{record.status === 'done' ? 'redo' : 'do it'}</Key>}
        <Key size="small" class="icon" onClick={() => setOpen(!open)} aria-expanded={open} aria-label={open ? 'Hide details' : 'Show details'}>{open ? '▴' : '▾'}</Key>
      </div>
      {open && (
        <div class="stack small" style={{ gap: 4 }}>
          {items.length ? items.map((l) => <span>{l}</span>) : <span class="soft">No exercise details saved for this session.</span>}
          {record.rating && <span class="soft">Felt: {ratingLabels[record.rating]}</span>}
          {(record.feedback ?? []).map((f) => <span class="soft">{feedbackSummary(f)}</span>)}
          {record.reason && <span class="soft">Reason: {record.reason}</span>}
        </div>
      )}
    </div>
  )
}
