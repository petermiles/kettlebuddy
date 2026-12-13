// Plan & settings (SettingsTab in UI/Dashboard.swift), plus moving your log between this phone and the Mac app.
import type { ComponentChildren } from 'preact'
import { useEffect, useState } from 'preact/hooks'
import { convertEquipment, duration, intervals, maxIndex, slotTimes, timeText, weekdayNames, weightLabel } from '../model/kettlebell'
import { lib } from '../model/library'
import { isLogFile, mergeLogs, type MergeSummary } from '../model/merge'
import type { Equipment, Exercise, StoreFile, Unit } from '../model/types'
import { canSpeak, chooseVoice, chosenVoice, englishVoices, onVoices, say } from '../speech'
import { Caps, Key, Segmented, Stepper, toast, useStore } from './kit'

export function SettingsTab() {
  const store = useStore()
  const s = store.settings
  return (
    <div class="page">
      <h1 class="title">plan & settings</h1>
      <Group title="your kettlebells"><Bells /></Group>
      <Group title="schedule">
        <p class="soft small">Your day's sessions are planned for these times. The phone doesn't send reminders: open the app when you're ready, or keep the Mac app for reminders.</p>
        <Segmented label="Schedule" value={s.scheduleMode} options={[['repeating', 'repeating'], ['exactTimes', 'exact times']]}
          onChange={(v) => store.updateSettings((x) => ({ ...x, scheduleMode: v }))} />
        {s.scheduleMode === 'repeating' ? (
          <div class="stack">
            <Labeled label="Every">
              <select class="field inline" value={s.intervalMinutes} onChange={(e) => store.updateSettings((x) => ({ ...x, intervalMinutes: +e.currentTarget.value }))}>
                {intervals.map((m) => <option value={m}>{duration(m)}</option>)}
              </select>
            </Labeled>
            <Labeled label="From">
              <select class="field inline" value={s.startMinute} onChange={(e) => store.updateSettings((x) => ({ ...x, startMinute: +e.currentTarget.value }))}>
                {range(5 * 60, 23 * 60 - 1, 30).map((m) => <option value={m}>{timeText(m)}</option>)}
              </select>
            </Labeled>
            <Labeled label="Until">
              <select class="field inline" value={s.endMinute} onChange={(e) => store.updateSettings((x) => ({ ...x, endMinute: +e.currentTarget.value }))}>
                {range(s.startMinute + 30, 24 * 60 - 30, 30).map((m) => <option value={m}>{timeText(m)}</option>)}
              </select>
            </Labeled>
          </div>
        ) : <ExactTimes />}
        <p class="soft small">{slotTimes().length === 0 ? 'No sessions: add a time.' : `${slotTimes().length} session${slotTimes().length === 1 ? '' : 's'} a day: ${slotTimes().map(timeText).join(', ')}.`}</p>
        <Caps>Training days</Caps>
        <div class="row-wrap">
          {[2, 3, 4, 5, 6, 7, 1].map((d) => {
            const on = s.trainingDays.includes(d)
            return (
              <Key size="small" tone={on ? 'ink' : 'plain'} aria-pressed={on}
                onClick={() => store.updateSettings((x) => ({ ...x, trainingDays: on ? x.trainingDays.filter((t) => t !== d) : [...x.trainingDays, d] }))}>
                {weekdayNames[d - 1]}
              </Key>
            )
          })}
        </div>
        <Labeled label="Mobility-only day">
          <select class="field inline" value={s.mobilityOnlyWeekday} onChange={(e) => store.updateSettings((x) => ({ ...x, mobilityOnlyWeekday: +e.currentTarget.value }))}>
            <option value={0}>None</option>
            {weekdayNames.map((n, i) => <option value={i + 1}>{n}</option>)}
          </select>
        </Labeled>
      </Group>
      <Group title="voice"><Voice /></Group>
      <Group title="exercises" flush>
        <p class="soft small" style={{ padding: '14px 16px 0' }}>Turn moves off to keep them out of every session. Bell moves: set the weight and reps you're at. Progression carries on from there.</p>
        {lib.exercises.map((e) => <ExerciseRow exercise={e} />)}
      </Group>
      <Group title="your data"><Data /></Group>
      <Group title="on your phone"><Install /></Group>
    </div>
  )
}

const range = (from: number, to: number, step: number) => {
  const out: number[] = []
  for (let m = from; m <= to; m += step) out.push(m)
  return out
}

function Group({ title, flush, children }: { title: string; flush?: boolean; children: ComponentChildren }) {
  return (
    <section class="stack">
      <h2 class="heading-sm">{title}</h2>
      <div class={`card stack${flush ? ' flush' : ''}`} style={flush ? { gap: 0 } : { gap: 14 }}>{children}</div>
    </section>
  )
}

const Labeled = ({ label, children }: { label: string; children: ComponentChildren }) => (
  <label class="spread"><span>{label}</span>{children}</label>
)

function Bells() {
  const store = useStore()
  const e = store.settings.equipment
  const [other, setOther] = useState('')
  const set = (next: Equipment) => store.updateSettings((x) => ({ ...x, equipment: next }))
  const sizes = [...new Set([...lib.kettlebell.commonSizes[e.unit], ...e.bells])].sort((a, b) => a - b)
  const parsed = Number(other.replace(',', '.'))
  const valid = parsed > 0 && parsed < 500
  return (
    <>
      <div class="stack">
        <Key selected={e.kind === 'adjustable'} wide onClick={() => set({ ...e, kind: 'adjustable' })}><span class="choice">adjustable bell<small>Yes4All, 7.8 to 40 lb</small></span></Key>
        <Key selected={e.kind === 'separate'} wide onClick={() => set({ ...e, kind: 'separate' })}><span class="choice">separate bells<small>any set, in lb or kg</small></span></Key>
      </div>
      {e.kind === 'separate' && (
        <div class="stack">
          <Segmented label="Unit" value={e.unit} options={[['lb', 'lb'], ['kg', 'kg']]} onChange={(u: Unit) => set(convertEquipment(e, u))} />
          <Caps>Tap the bells you have</Caps>
          <div class="row-wrap">
            {sizes.map((w) => {
              const owned = e.bells.includes(w)
              return (
                <Key size="small" tone={owned ? 'ink' : 'plain'} aria-pressed={owned} aria-label={`${w} ${e.unit} bell`}
                  onClick={() => set({ ...e, bells: owned ? e.bells.filter((b) => b !== w) : [...e.bells, w] })}>
                  {w} {e.unit}
                </Key>
              )
            })}
          </div>
          <form class="row" onSubmit={(ev) => {
            ev.preventDefault()
            if (!valid) return
            if (!e.bells.includes(parsed)) set({ ...e, bells: [...e.bells, parsed] })
            setOther('')
          }}>
            <input class="field" style={{ width: 130 }} inputMode="decimal" placeholder="Other weight" value={other} onInput={(ev) => setOther(ev.currentTarget.value)} aria-label="Other weight" />
            <span class="soft">{e.unit}</span>
            <Key size="small" type="submit" disabled={!valid}>add</Key>
          </form>
        </div>
      )}
      <p class="soft small">
        {e.kind === 'adjustable' ? 'Sessions tell you which plates to keep on the bell.'
          : e.bells.length === 0 ? 'Pick at least one bell. Until then the app uses the adjustable bell\'s weights.'
          : 'Sessions tell you which bell to pick up, and progression steps up to your next heavier bell. Weights you\'ve reached move to the nearest bell you have.'}
      </p>
    </>
  )
}

function ExactTimes() {
  const store = useStore()
  const times = store.settings.exactTimes
  const [adding, setAdding] = useState('12:00')
  return (
    <div class="stack">
      <div class="row-wrap">
        {[...new Set(times)].sort((a, b) => a - b).map((t) => (
          <Key size="small" aria-label={`Remove ${timeText(t)}`} onClick={() => store.updateSettings((x) => ({ ...x, exactTimes: x.exactTimes.filter((m) => m !== t) }))}>
            {timeText(t)} ✕
          </Key>
        ))}
      </div>
      <form class="row" onSubmit={(e) => {
        e.preventDefault()
        const [h, m] = adding.split(':').map(Number)
        if (Number.isFinite(h) && Number.isFinite(m)) store.updateSettings((x) => ({ ...x, exactTimes: [...x.exactTimes, h * 60 + m] }))
      }}>
        <input class="field" type="time" style={{ width: 150 }} value={adding} onInput={(e) => setAdding(e.currentTarget.value)} aria-label="Time to add" />
        <Key size="small" type="submit">add time</Key>
      </form>
    </div>
  )
}

function Voice() {
  const store = useStore()
  const [voices, setVoices] = useState(englishVoices)
  const [chosen, setChosen] = useState(chosenVoice)
  useEffect(() => onVoices(() => setVoices(englishVoices())), [])
  if (!canSpeak()) return <p class="soft small">This browser can't speak, so sessions run silently.</p>
  return (
    <>
      <label class="check-row">
        <input type="checkbox" checked={store.settings.voiceEnabled} onChange={(e) => {
          const on = e.currentTarget.checked
          store.updateSettings((x) => ({ ...x, voiceEnabled: on }))
        }} />
        <span>Spoken cues during sessions</span>
      </label>
      <Labeled label="Voice">
        <select class="field inline" style={{ maxWidth: 220 }} value={chosen} onChange={(e) => {
          chooseVoice(e.currentTarget.value)
          setChosen(e.currentTarget.value)
        }}>
          <option value="">Automatic</option>
          {voices.map((v) => <option value={v.voiceURI}>{v.name} ({v.lang})</option>)}
        </select>
      </Labeled>
      <div><Key size="small" onClick={() => say('Snap your hips forward and squeeze your glutes. Rest 45 seconds.', true)}>test voice</Key></div>
      <p class="soft tiny">On iPhone, nicer voices come from Settings › Accessibility › Spoken Content › Voices › English: download an Enhanced or Premium voice, then pick it here.</p>
    </>
  )
}

function ExerciseRow({ exercise: e }: { exercise: Exercise }) {
  const store = useStore()
  const on = !store.settings.excluded.includes(e.id)
  const p = store.progressOf(e.id)
  return (
    <div class="list-row">
      <label class="check-row" style={{ alignItems: 'center' }}>
        <input type="checkbox" checked={on} onChange={() => store.updateSettings((x) => ({ ...x, excluded: on ? [...x.excluded, e.id] : x.excluded.filter((id) => id !== e.id) }))} />
        <span class={on ? '' : 'soft'}>{e.name}</span>
      </label>
      {e.kind === 'bell' && on && (
        <div class="row-wrap" style={{ paddingLeft: 34 }}>
          <select class="field inline" style={{ padding: '6px 30px 6px 10px', fontSize: 15 }} value={p.weightIndex} aria-label={`Weight for ${e.name}`}
            onChange={(ev) => store.setProgress(e.id, +ev.currentTarget.value, p.reps)}>
            {Array.from({ length: maxIndex() + 1 }, (_, i) => <option value={i}>{weightLabel(i)}</option>)}
          </select>
          <Stepper label="reps" value={`${p.reps} ${e.timed ? 's' : 'reps'}`} minusDisabled={p.reps <= 1}
            onMinus={() => store.setProgress(e.id, p.weightIndex, p.reps - e.repStep)} onPlus={() => store.setProgress(e.id, p.weightIndex, p.reps + e.repStep)} />
        </div>
      )}
    </div>
  )
}

/** Sends a file to the share sheet where there is one (iPhone: Save to Files, AirDrop), else downloads it. */
async function shareOrDownload(name: string, text: string) {
  const file = new File([text], name, { type: 'application/json' })
  if (navigator.canShare?.({ files: [file] })) {
    try {
      await navigator.share({ files: [file], title: name })
      return
    } catch (e) {
      if ((e as DOMException).name === 'AbortError') return
    }
  }
  const url = URL.createObjectURL(file)
  const a = Object.assign(document.createElement('a'), { href: url, download: name })
  a.click()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

function Data() {
  const store = useStore()
  const [pending, setPending] = useState<{ file: StoreFile; name: string } | null>(null)
  const [useMac, setUseMac] = useState(true)
  const [confirmReset, setConfirmReset] = useState(false)

  const pick = (ev: Event) => {
    const input = ev.currentTarget as HTMLInputElement
    const f = input.files?.[0]
    input.value = ''
    if (!f) return
    f.text().then((t) => {
      const parsed: unknown = JSON.parse(t)
      if (!isLogFile(parsed)) throw new Error('not a log')
      setPending({ file: parsed, name: f.name })
    }).catch(() => toast("That file isn't a Kettlebell Buddy log.json."))
  }

  const merge = () => {
    if (!pending) return
    const { file, summary } = mergeLogs(store.file(), pending.file, useMac)
    store.replace(file)
    setPending(null)
    toast(describe(summary))
  }

  const sessions = store.records.filter((r) => r.status === 'done').length
  return (
    <>
      <p class="small">Everything stays on this phone (in the browser's storage for this site). {sessions} finished session{sessions === 1 ? '' : 's'}, {store.checkIns.length} check-in{store.checkIns.length === 1 ? '' : 's'} so far, since {store.startDate.toLocaleDateString()}.</p>
      <div class="stack">
        <Caps>Bring in your Mac's log</Caps>
        <p class="soft small">The Mac app keeps a copy in iCloud Drive › Kettlebell Buddy › log.json: pick that one (or AirDrop <code>~/Library/Application Support/KettlebellCoach/log.json</code>). Sessions, check-ins and progression from both are kept.</p>
        <label class="key wide" style={{ position: 'relative' }}>
          import log.json…
          <input type="file" accept=".json,application/json" onChange={pick} style={{ position: 'absolute', inset: 0, opacity: 0, cursor: 'pointer' }} />
        </label>
        {pending && (
          <div class="card stack" style={{ background: 'var(--ground)' }}>
            <span class="medium">{pending.name}: {pending.file.records.length} sessions, {pending.file.checkIns?.length ?? 0} check-ins</span>
            <label class="check-row">
              <input type="checkbox" checked={useMac} onChange={(e) => setUseMac(e.currentTarget.checked)} />
              <span>Use that file's settings (schedule, days, kettlebells, moves you turned off), so both plan the same sessions</span>
            </label>
            <div class="row">
              <Key tone="signal" onClick={merge}>merge it in</Key>
              <Key onClick={() => setPending(null)}>cancel</Key>
            </div>
          </div>
        )}
      </div>
      <div class="stack">
        <Caps>Take your log to the Mac</Caps>
        <p class="soft small">Exports everything in the Mac app's format. AirDrop it or save it to iCloud Drive, then in the Mac app choose Session › Import Log… to merge it in.</p>
        <Key wide onClick={() => shareOrDownload('log.json', JSON.stringify(store.file(), null, 2))}>export log.json</Key>
      </div>
      <div class="stack">
        <Caps>Start over</Caps>
        {confirmReset ? (
          <div class="row-wrap">
            <Key onClick={() => {
              localStorage.removeItem('kettlebell-buddy/log.json')
              location.reload()
            }}>erase everything on this phone</Key>
            <Key onClick={() => setConfirmReset(false)}>keep it</Key>
          </div>
        ) : <Key onClick={() => setConfirmReset(true)}>erase this phone's log…</Key>}
      </div>
    </>
  )
}

function describe(s: MergeSummary) {
  const parts = [`${s.sessions} session${s.sessions === 1 ? '' : 's'}`, `${s.checkIns} check-in${s.checkIns === 1 ? '' : 's'}`]
  if (s.workouts) parts.push(`${s.workouts} workout${s.workouts === 1 ? '' : 's'}`)
  return `Merged: ${parts.join(', ')} added.`
}

function Install() {
  const standalone = matchMedia('(display-mode: standalone)').matches || (navigator as Navigator & { standalone?: boolean }).standalone === true
  const [prompt, setPrompt] = useState<(Event & { prompt: () => Promise<void> }) | null>(null)
  useEffect(() => {
    const on = (e: Event) => {
      e.preventDefault()
      setPrompt(e as Event & { prompt: () => Promise<void> })
    }
    addEventListener('beforeinstallprompt', on)
    return () => removeEventListener('beforeinstallprompt', on)
  }, [])
  if (standalone) return <p class="small">Installed: Kettlebell Buddy runs from your home screen and works offline.</p>
  return (
    <>
      <p class="small">Add it to your home screen: it opens full screen and works offline.</p>
      {prompt ? <Key tone="signal" onClick={() => prompt.prompt()}>install</Key> : (
        <ul class="bullets small">
          <li>iPhone (Safari): tap Share, then Add to Home Screen.</li>
          <li>Android (Chrome): tap ⋮, then Install app.</li>
        </ul>
      )}
    </>
  )
}
