// The guided session (UI/SessionFlowView.swift): prompt → guided sets with rest timers → a rating for each move.
import { useEffect, useMemo, useRef, useState } from 'preact/hooks'
import { isAdjustable, maxIndex, setUpText, settings, timeText, unit, weight, weightLabel } from '../model/kettlebell'
import { exercise, ids, lib } from '../model/library'
import { amountText, changeLabel, extraItem, ratingLabels, sessionMinutes, sideSets } from '../model/program'
import type { Change, Exercise, MoveFeedback, Rating, SessionItem, Side, Slot } from '../model/types'
import { say, stopSpeaking } from '../speech'
import { CountdownRing, Caps, Key, useStore } from './kit'
import { ExerciseInfo, MuscleMap } from './library'
import { PlateDiagram } from './plates'
import { ExerciseVisual } from './visual'

export type Outcome =
  | { kind: 'done'; feedback: MoveFeedback[]; weights: Record<string, number>; added: SessionItem[] }
  | { kind: 'skipped'; reason: string }
  | { kind: 'closed' }

interface Step {
  itemIndex: number
  set: number
  side?: Side
  /** The item's first step: announce the move and its cues. */
  first: boolean
}

type Stage = 'prompt' | 'skipping' | 'active' | 'rate'
type Phase = 'dial' | 'getReady' | 'work' | 'rest'

const skipReasons = ['In a meeting', 'Pain or injury', 'Low energy', 'Away from my desk']
const getReadySeconds = 3
const cueSeconds = 6

/** Keeps the screen on while a session runs (where the browser supports it). */
function useWakeLock(on: boolean) {
  useEffect(() => {
    if (!on || !('wakeLock' in navigator)) return
    let lock: WakeLockSentinel | undefined
    let cancelled = false
    const request = () => navigator.wakeLock.request('screen').then((l) => {
      if (cancelled) l.release()
      else lock = l
    }).catch(() => {})
    const onVisible = () => {
      if (document.visibilityState === 'visible') request()
    }
    request()
    document.addEventListener('visibilitychange', onVisible)
    return () => {
      cancelled = true
      document.removeEventListener('visibilitychange', onVisible)
      lock?.release().catch(() => {})
    }
  }, [on])
}

export function SessionFlow({ slot, notes, trial, finish }: { slot: Slot; notes: string[]; trial?: boolean; finish: (o: Outcome) => void }) {
  const store = useStore()
  const [stage, setStage] = useState<Stage>('prompt')
  const [skipFrom, setSkipFrom] = useState<Stage>('prompt')
  const [otherReason, setOtherReason] = useState<string | null>(null)
  const [pausedBySkip, setPausedBySkip] = useState(false)
  const [stepIndex, setStepIndex] = useState(0)
  const [phase, setPhase] = useState<Phase>('work')
  const [deadline, setDeadline] = useState<number | null>(null)
  const [countTotal, setCountTotal] = useState(1)
  const [pausedRemaining, setPausedRemaining] = useState<number | null>(null)
  const [stepStart, setStepStart] = useState(Date.now())
  const [startedAt, setStartedAt] = useState(Date.now())
  const [endedAt, setEndedAt] = useState<number | null>(null)
  const [now, setNow] = useState(Date.now())
  const [usedWeights, setUsedWeights] = useState<Record<string, number>>({})
  const [feedback, setFeedback] = useState<Record<string, MoveFeedback>>({})
  const [extraItems, setExtraItems] = useState<SessionItem[]>([])
  /** A step to enter once it exists: the first set of a move added on the finish screen. */
  const [queuedStep, setQueuedStep] = useState<number | null>(null)
  const scroller = useRef<HTMLDivElement>(null)

  const session = useMemo(() => ({ ...slot.session, items: [...slot.session.items, ...extraItems] }), [slot, extraItems])
  const steps = useMemo<Step[]>(
    () => session.items.flatMap((item, i) => sideSets(item).map((s, n) => ({ itemIndex: i, set: s.set, side: s.side, first: n === 0 }))),
    [session],
  )
  const firstWeight = session.items.find((i) => i.weightIndex !== undefined)?.weightIndex
  const kindTitle = session.kind === 'strength' ? 'Kettlebell session' : session.kind === 'mobility' ? 'Mobility break' : 'Skill practice'

  useWakeLock(stage === 'active')
  useEffect(() => () => stopSpeaking(), [])
  useEffect(() => {
    if (queuedStep === null || queuedStep >= steps.length) return
    setQueuedStep(null)
    enterStep(queuedStep)
  }, [queuedStep, steps])
  useEffect(() => scroller.current?.scrollTo(0, 0), [stage, stepIndex, phase === 'rest'])

  /** The dial index to set before step `index`: the first set of a bell item whose weight differs from the last bell item's. */
  const dialChange = (index: number) => {
    const step = steps[index]
    if (!step?.first) return undefined
    const w = session.items[step.itemIndex].weightIndex
    if (w === undefined) return undefined
    const previous = session.items.slice(0, step.itemIndex).findLast((i) => i.weightIndex !== undefined)?.weightIndex
    return previous === w ? undefined : w
  }

  const startCountdown = (seconds: number) => {
    const t = Date.now()
    setNow(t)
    setCountTotal(Math.max(seconds, 1))
    setPausedRemaining(null)
    setDeadline(t + seconds * 1000)
  }
  const clearCountdown = () => {
    setDeadline(null)
    setPausedRemaining(null)
  }

  const enterStep = (index: number) => {
    const step = steps[index]
    const item = session.items[step.itemIndex]
    const e = exercise(item.exerciseID)
    setStepIndex(index)
    setStepStart(Date.now())
    clearCountdown()
    const amount = item.reps !== undefined ? `${item.reps} reps` : `${item.seconds ?? 0} seconds`
    const side = step.side ? `, ${step.side} side` : ''
    const dial = dialChange(index)
    const parts: string[] = []
    if (dial !== undefined) parts.push(setUpText(dial))
    if (step.first) {
      parts.push(`${e.name}. ${amount}${side}`)
      if (item.seconds === undefined && e.cues[0]) parts.push(e.cues[0])
    } else {
      parts.push(`Set ${step.set}${side}. ${amount}`)
    }
    if (dial !== undefined) parts.push(`Tap when it's set`)
    else if (item.seconds !== undefined) parts.push('Get ready')
    say(parts.join('. '))
    if (dial !== undefined) setPhase('dial')
    else beginGetReady()
  }

  const beginGetReady = () => {
    setPhase('getReady')
    startCountdown(getReadySeconds)
  }

  const startWork = () => {
    const step = steps[stepIndex]
    const item = session.items[step.itemIndex]
    setPhase('work')
    if (item.seconds !== undefined) {
      startCountdown(item.seconds)
      say('Go')
    } else {
      // Tempo: 3 s a rep, 2 s for the swing.
      startCountdown((item.reps ?? 0) * (item.exerciseID === ids.swing ? 2 : 3))
      if (!step.first) say('Go')
    }
  }

  const completeStep = () => {
    clearCountdown()
    if (stepIndex + 1 >= steps.length) {
      say('Done. Nice work.')
      setEndedAt(Date.now())
      setStage('rate')
      return
    }
    const current = steps[stepIndex]
    const next = steps[stepIndex + 1]
    const rest = next.itemIndex === current.itemIndex && next.set === current.set
      ? 5 // switching sides
      : next.itemIndex !== current.itemIndex ? 20 : session.items[current.itemIndex].restSeconds
    setPhase('rest')
    startCountdown(rest)
    say(rest <= 5 ? 'Switch sides' : `Rest ${rest} seconds`)
  }

  const endRest = () => {
    if (stepIndex + 1 < steps.length) enterStep(stepIndex + 1)
  }

  const togglePause = () => {
    if (pausedRemaining !== null) {
      const t = Date.now()
      setNow(t)
      setDeadline(t + pausedRemaining)
      setPausedRemaining(null)
    } else if (deadline !== null) {
      setPausedRemaining(Math.max(deadline - Date.now(), 0))
      setDeadline(null)
    }
  }

  const primaryAction = () => {
    if (phase === 'dial') beginGetReady()
    else if (phase === 'getReady') startWork()
    else if (phase === 'work') completeStep()
    else endRest()
  }

  const begin = () => {
    setStage('active')
    setStartedAt(Date.now())
    setEndedAt(null)
    enterStep(0)
  }

  // The clock: a deadline-based countdown, so time spent with the screen off still counts.
  const tick = useRef(() => {})
  tick.current = () => {
    const t = Date.now()
    setNow(t)
    if (stage !== 'active' || deadline === null || t < deadline) return
    if (phase === 'rest') endRest()
    else if (phase === 'getReady') startWork()
    else if (phase === 'work') {
      if (session.items[steps[stepIndex].itemIndex].seconds !== undefined) say('Time')
      completeStep()
    }
  }
  useEffect(() => {
    const id = setInterval(() => tick.current(), 250)
    return () => clearInterval(id)
  }, [])

  // Space / Return = the main key, P = pause, on a keyboard.
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (stage !== 'active' || (e.target as HTMLElement)?.tagName === 'INPUT') return
      if (e.key === ' ' || e.key === 'Enter') {
        e.preventDefault()
        primaryAction()
      } else if (e.key === 'p' || e.key === 'P') togglePause()
    }
    addEventListener('keydown', onKey)
    return () => removeEventListener('keydown', onKey)
  })

  const openSkip = () => {
    setSkipFrom(stage)
    setOtherReason(null)
    if (stage === 'active' && deadline !== null) {
      togglePause()
      setPausedBySkip(true)
    }
    setStage('skipping')
  }
  const closeSkip = () => {
    setStage(skipFrom)
    if (pausedBySkip) {
      setPausedBySkip(false)
      togglePause()
    }
  }

  const isPaused = pausedRemaining !== null
  const remaining = pausedRemaining ?? (deadline === null ? 0 : Math.max(deadline - now, 0))
  const remainingSeconds = Math.ceil(remaining / 1000)
  const ringFraction = countTotal > 0 ? Math.min(remaining / 1000 / countTotal, 1) : 0
  const ringTint = isPaused ? 'var(--screen-soft)' : phase === 'rest' ? 'var(--screen-text)' : 'var(--signal)'

  const close = () => finish({ kind: 'closed' })

  return (
    <div class="layer" ref={scroller} role="dialog" aria-label={session.title}>
      <div class="layer-inner">
        {stage === 'prompt' && (
          <Prompt
            kindTitle={kindTitle} slot={slot} title={session.title} minutes={sessionMinutes(session)} notes={notes}
            items={session.items} firstWeight={firstWeight} trial={trial}
            begin={begin} skip={openSkip} close={close}
          />
        )}
        {stage === 'skipping' && (
          <div class="stack-lg" style={{ paddingTop: 12 }}>
            <h1 class="title-lg">skip {session.title.toLowerCase()}?</h1>
            <p class="soft">Pick a reason. It goes in your log so you can spot patterns.</p>
            <div class="stack">
              {skipReasons.map((r) => <Key wide size="big" onClick={() => finish({ kind: 'skipped', reason: r })}>{r.toLowerCase()}</Key>)}
              <Key wide size="big" onClick={() => setOtherReason('')}>other…</Key>
            </div>
            {otherReason !== null && (
              <form class="stack" onSubmit={(e) => {
                e.preventDefault()
                if (otherReason.trim()) finish({ kind: 'skipped', reason: otherReason.trim() })
              }}>
                <input class="field" placeholder="Reason" value={otherReason} autoFocus onInput={(e) => setOtherReason(e.currentTarget.value)} aria-label="Reason" />
                <Key tone="signal" wide type="submit" disabled={!otherReason.trim()}>skip this session</Key>
                <p class="soft tiny center">Skip stays off until you type a few words, so your log always says why.</p>
              </form>
            )}
            <Key onClick={closeSkip}>back</Key>
          </div>
        )}
        {stage === 'active' && (
          <Active
            steps={steps} stepIndex={stepIndex} phase={phase} items={session.items} now={now} stepStart={stepStart}
            ring={{ fraction: ringFraction, seconds: remainingSeconds, tint: ringTint }} isPaused={isPaused}
            dialChange={dialChange} primary={primaryAction} togglePause={togglePause} endRest={endRest} stopEarly={openSkip}
          />
        )}
        {stage === 'rate' && (
          <Rate
            title={session.title} items={session.items} startedAt={startedAt} endedAt={endedAt ?? now}
            usedWeights={usedWeights} setUsedWeights={setUsedWeights} feedback={feedback} setFeedback={setFeedback}
            suggestion={trial ? undefined : store.suggestedExtra(session)}
            addExtra={(item) => {
              setQueuedStep(steps.length)
              setExtraItems([...extraItems, item])
              setStage('active')
              setEndedAt(null)
            }}
            done={() => {
              const rated = session.items.filter((i) => exercise(i.exerciseID).kind !== 'mobility')
              const weights = Object.fromEntries(Object.entries(usedWeights).filter(([id, w]) => session.items.find((i) => i.exerciseID === id)?.weightIndex !== w))
              finish({ kind: 'done', feedback: rated.flatMap((i) => (feedback[i.exerciseID] ? [feedback[i.exerciseID]] : [])), weights, added: extraItems })
            }}
          />
        )}
      </div>
    </div>
  )
}

function Prompt({ kindTitle, slot, title, minutes, notes, items, firstWeight, trial, begin, skip, close }: {
  kindTitle: string
  slot: Slot
  title: string
  minutes: number
  notes: string[]
  items: SessionItem[]
  firstWeight?: number
  trial?: boolean
  begin: () => void
  skip: () => void
  close: () => void
}) {
  return (
    <>
      <div class="layer-top">
        <Caps>{kindTitle} · {timeText(slot.minute)} · about {minutes} min</Caps>
        <Key size="small" onClick={close} aria-label="Close">not now</Key>
      </div>
      <h1 class="title-lg">{title.toLowerCase()}</h1>
      {notes.length > 0 && (
        <div class="card stack">
          <Caps tone="ink">Tailored for today</Caps>
          <ul class="bullets">{notes.map((n) => <li>{n}</li>)}</ul>
        </div>
      )}
      <div class="card flush">
        {items.map((item) => (
          <div class="list-row">
            <div class="medium" style={{ fontSize: 19 }}>{exercise(item.exerciseID).name}</div>
            <div class="row-wrap">
              <span class="mono">{amountText(item)}</span>
              {item.weightIndex !== undefined && (
                <span class="mono medium" style={{ background: 'var(--screen)', color: 'var(--screen-text)', borderRadius: 8, padding: '2px 10px' }}>
                  @ {weightLabel(item.weightIndex)}
                </span>
              )}
            </div>
          </div>
        ))}
      </div>
      {firstWeight !== undefined && <div class="card"><PlateDiagram weightIndex={firstWeight} /></div>}
      <div class="layer-foot">
        <Key tone="signal" size="big" wide onClick={begin}>start</Key>
        {!trial && <Key wide onClick={skip}>skip…</Key>}
      </div>
    </>
  )
}

function DialBanner({ weightIndex, headline }: { weightIndex: number; headline: string }) {
  return (
    <div class="card row" style={{ border: '1.5px solid var(--ink)', padding: 14, alignItems: 'center' }}>
      <div class="grow medium" style={{ fontSize: 20 }}>{headline}</div>
      <PlateDiagram weightIndex={weightIndex} compact />
    </div>
  )
}

function Active({ steps, stepIndex, phase, items, now, stepStart, ring, isPaused, dialChange, primary, togglePause, endRest, stopEarly }: {
  steps: Step[]
  stepIndex: number
  phase: Phase
  items: SessionItem[]
  now: number
  stepStart: number
  ring: { fraction: number; seconds: number; tint: string }
  isPaused: boolean
  dialChange: (i: number) => number | undefined
  primary: () => void
  togglePause: () => void
  endRest: () => void
  stopEarly: () => void
}) {
  const done = stepIndex + (phase === 'rest' ? 1 : 0)
  const resting = phase === 'rest' && stepIndex + 1 < steps.length
  const step = steps[resting ? stepIndex + 1 : stepIndex]
  if (!step) return null
  const item = items[step.itemIndex]
  const e = exercise(item.exerciseID)
  const setText = step.set > item.sets ? 'extra set' : `set ${step.set} of ${item.sets}`
  const amount = item.reps !== undefined ? `${item.reps} reps` : `${item.seconds ?? 0} s`
  const caption = isPaused ? 'Paused' : phase === 'getReady' ? 'Get ready' : phase === 'work' ? (item.seconds !== undefined ? 'Time left' : 'Steady reps') : ''
  const cue = e.cues.length ? e.cues[Math.floor(Math.max(now - stepStart, 0) / 1000 / cueSeconds) % e.cues.length] : undefined
  const dial = dialChange(resting ? stepIndex + 1 : stepIndex)
  const primaryTitle = phase === 'dial' ? (isAdjustable() ? 'dial is set' : 'bell is ready') : phase === 'getReady' ? 'start now' : 'set done'

  return (
    <>
      <div class="stack" style={{ gap: 8 }}>
        <div class="spread">
          <Caps>Step {stepIndex + 1} of {steps.length}{phase === 'rest' ? ' · rest' : ''}</Caps>
          <button type="button" class="soft small" style={{ background: 'none', border: 0, textDecoration: 'underline', padding: 6 }} onClick={stopEarly}>stop early…</button>
        </div>
        <div class="progress-bar"><div style={{ width: `${(done / Math.max(steps.length, 1)) * 100}%` }} /></div>
      </div>

      <div class="two-col stack-lg">
        <ExerciseVisual exercise={e} />
        {/* Resting, the countdown comes first; the figure below teaches the next move. */}
        <div class="stack-lg" style={{ order: resting ? -1 : 0 }}>
          {resting ? (
            <div class="display stack" style={{ alignItems: 'center', textAlign: 'center' }}>
              <div style={{ fontSize: 30, fontWeight: 300 }}>rest</div>
              <CountdownRing {...ring} size={150} />
              <Caps tone="screen">{isPaused ? 'Paused' : 'Up next'}</Caps>
              <div class="medium" style={{ fontSize: 22 }}>{e.name} · {setText}</div>
              <div style={{ fontSize: 22, color: 'var(--signal)' }}>{amount}{step.side ? ` · ${step.side} side` : ''}</div>
            </div>
          ) : (
            <div class="display stack" style={{ gap: 12 }}>
              <div class="row" style={{ alignItems: 'center' }}>
                <div class="grow">
                  <div style={{ fontSize: 40, fontWeight: 300, lineHeight: 1.1 }}>{setText}</div>
                  <div style={{ fontSize: 40, fontWeight: 400, lineHeight: 1.1, color: 'var(--signal)' }}>{amount}</div>
                </div>
                {phase !== 'dial' && (
                  <div class="stack" style={{ alignItems: 'center', gap: 4 }}>
                    <CountdownRing {...ring} size={104} />
                    <Caps tone="screen">{caption || ' '}</Caps>
                  </div>
                )}
              </div>
              <hr class="rule" />
              <div>
                {step.side && <div class="medium" style={{ fontSize: 26, color: 'var(--signal)' }}>{step.side} side</div>}
                <div class="medium" style={{ fontSize: 24, lineHeight: 1.25 }}>{e.name}</div>
              </div>
            </div>
          )}
          {dial !== undefined && <DialBanner weightIndex={dial} headline={setUpText(dial, resting)} />}
          {!resting && cue && <p class="medium" style={{ fontSize: 22, lineHeight: 1.35 }}>{cue}</p>}
          {!resting && (
            <details>
              <summary>Details</summary>
              <div class="stack-lg" style={{ paddingTop: 12 }}>
                {e.primary.length > 0 && <MuscleMap primary={e.primary} secondary={e.secondary} height={170} />}
                <ExerciseInfo exercise={e} showWhy={step.first} />
              </div>
            </details>
          )}
        </div>
      </div>

      <div class="layer-foot">
        {resting ? (
          <Key tone="signal" size="big" wide onClick={endRest}>skip rest</Key>
        ) : (
          <div class="row">
            <Key tone="signal" size="big" class="grow" onClick={primary}>{primaryTitle}</Key>
            {(phase === 'getReady' || phase === 'work') && <Key size="big" onClick={togglePause}>{isPaused ? 'resume' : 'pause'}</Key>}
          </div>
        )}
        {resting && <Key wide onClick={togglePause}>{isPaused ? 'resume' : 'pause'}</Key>}
      </div>
    </>
  )
}

function Rate({ title, items, startedAt, endedAt, usedWeights, setUsedWeights, feedback, setFeedback, suggestion, addExtra, done }: {
  title: string
  items: SessionItem[]
  startedAt: number
  endedAt: number
  usedWeights: Record<string, number>
  setUsedWeights: (w: Record<string, number>) => void
  feedback: Record<string, MoveFeedback>
  setFeedback: (f: Record<string, MoveFeedback>) => void
  suggestion?: SessionItem
  addExtra: (item: SessionItem) => void
  done: () => void
}) {
  const store = useStore()
  const s = { sets: 0, reps: 0, held: 0, pounds: 0 }
  for (const item of items) {
    const n = sideSets(item).length
    s.sets += item.sets
    if (item.reps !== undefined) {
      s.reps += n * item.reps
      if (item.weightIndex !== undefined) s.pounds += n * item.reps * weight(usedWeights[item.exerciseID] ?? item.weightIndex)
    }
    if (item.seconds !== undefined) s.held += n * item.seconds
  }
  const minutes = Math.max(1, Math.round((endedAt - startedAt) / 60000))
  const stats: [string, string][] = [[`${s.sets}`, s.sets === 1 ? 'set' : 'sets']]
  if (s.reps > 0) stats.push([`${s.reps}`, 'reps'])
  if (s.pounds > 0) stats.push([Math.round(s.pounds).toLocaleString(), `${unit()} moved`])
  if (s.held > 0) stats.push([`${s.held}`, 'seconds held'])
  stats.push([`${minutes}`, minutes === 1 ? 'minute' : 'minutes'])
  const rated = items.filter((i) => exercise(i.exerciseID).kind !== 'mobility')
  const inSession = new Set(items.map((i) => i.exerciseID))
  const addable = lib.categories
    .map((c) => [c, lib.exercises.filter((e) => e.category === c.key && !inSession.has(e.id) && !settings.excluded.includes(e.id)).sort((a, b) => (a.name < b.name ? -1 : 1))] as const)
    .filter(([, list]) => list.length)

  const setRating = (item: SessionItem, r: Rating) => {
    const id = item.exerciseID
    const next = { ...feedback }
    if (next[id]?.rating === r) delete next[id]
    else next[id] = { exerciseID: id, rating: r, change: r === 'right' ? undefined : (next[id]?.change ?? 'reps') }
    setFeedback(next)
  }
  const setChange = (id: string, c: Change) => setFeedback({ ...feedback, [id]: { ...feedback[id], change: c } })

  return (
    <>
      <div class="stack center" style={{ paddingTop: 12 }}>
        <h1 class="title-lg" style={{ fontSize: 52 }}>nice work.</h1>
        <p class="soft">{title} is done.</p>
      </div>
      <div class="display" style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(96px, 1fr))', gap: 14 }}>
        {stats.map(([v, l]) => (
          <div class="stack" style={{ gap: 2 }}>
            <div class="mono" style={{ fontSize: 36, fontWeight: 300, lineHeight: 1.1 }}>{v}</div>
            <Caps tone="screen">{l}</Caps>
          </div>
        ))}
      </div>

      {rated.length > 0 && (
        <section class="stack">
          <h2 class="heading">how did each move feel?</h2>
          {rated.map((item) => {
            const id = item.exerciseID
            const f = feedback[id]
            const timed = item.seconds !== undefined
            const up = f?.rating === 'tooEasy'
            return (
              <div class="card stack">
                <div class="medium">{exercise(id).name}</div>
                {item.weightIndex !== undefined ? (
                  <label class="row small">
                    <span class="soft">Weight you used</span>
                    <select class="field inline" value={usedWeights[id] ?? item.weightIndex} onChange={(e) => setUsedWeights({ ...usedWeights, [id]: +e.currentTarget.value })}>
                      {Array.from({ length: maxIndex() + 1 }, (_, i) => <option value={i}>{weightLabel(i)}{i === item.weightIndex ? ' (planned)' : ''}</option>)}
                    </select>
                  </label>
                ) : <span class="soft small">Bodyweight</span>}
                <div class="row-wrap" role="group" aria-label="How it felt">
                  {(['tooEasy', 'right', 'tooHard'] as Rating[]).map((r) => (
                    <Key size="small" selected={f?.rating === r} onClick={() => setRating(item, r)}>{ratingLabels[r].toLowerCase()}</Key>
                  ))}
                </div>
                {f && f.rating !== 'right' && (
                  item.weightIndex !== undefined ? (
                    <div class="stack" style={{ gap: 6 }}>
                      <Caps>Next time</Caps>
                      <div class="row-wrap">
                        {(['weight', 'reps', 'both'] as Change[]).map((c) => (
                          <Key size="small" selected={f.change === c} onClick={() => setChange(id, c)}>{changeLabel(c, up, timed).toLowerCase()}</Key>
                        ))}
                      </div>
                    </div>
                  ) : <span class="small">Next time: {changeLabel('reps', up, timed).toLowerCase()}</span>
                )}
                {f?.rating === 'right' && <span class="soft small">Next time: same</span>}
              </div>
            )
          })}
          <p class="soft tiny">Too easy or too hard? Pick what changes next time: the weight, the reps or both. Moves you don't rate stay the same. Used a different weight? Set it so your log and progression stay right.</p>
        </section>
      )}

      <section class="stack">
        <h2 class="heading-sm">want one more?</h2>
        {suggestion && (
          <Key wide style={{ whiteSpace: 'normal', textAlign: 'left', padding: '10px 14px 13px' }} onClick={() => addExtra(suggestion)}>
            add {exercise(suggestion.exerciseID).name} · {amountText(suggestion)}{suggestion.weightIndex !== undefined ? ` @ ${weightLabel(suggestion.weightIndex)}` : ''}
          </Key>
        )}
        <select class="field" value="" aria-label="Pick an exercise to add" onChange={(e) => {
          const id = e.currentTarget.value
          if (id) addExtra(extraItem(exercise(id), store.progress))
        }}>
          <option value="">{suggestion ? 'pick another…' : 'pick an exercise…'}</option>
          {addable.map(([c, list]) => (
            <optgroup label={c.label}>{list.map((e: Exercise) => <option value={e.id}>{e.name}</option>)}</optgroup>
          ))}
        </select>
      </section>

      <div class="layer-foot">
        <Key tone="signal" size="big" wide onClick={done}>done</Key>
      </div>
    </>
  )
}
