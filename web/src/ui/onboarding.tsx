// First run (UI/Onboarding.swift, without the notifications step: the web app has no reminders).
import { useState } from 'preact/hooks'
import { convertEquipment, timeText, slotTimes, intervals, duration } from '../model/kettlebell'
import { lib } from '../model/library'
import { isLogFile, mergeLogs } from '../model/merge'
import type { Unit } from '../model/types'
import { Caps, Key, Segmented, toast, useStore } from './kit'

const steps = ['welcome', 'your kettlebell', 'your day', 'done']

/** iPhone or iPad Safari, not the home screen app. */
function inSafariOnIPhone() {
  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)
  return ios && !(navigator as Navigator & { standalone?: boolean }).standalone
}
const dayOrder = [2, 3, 4, 5, 6, 7, 1]
const dayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday']

export function Onboarding({ finish }: { finish: (trial: boolean) => void }) {
  const store = useStore()
  const [step, setStep] = useState(0)
  const s = store.settings
  const e = s.equipment

  const importMac = (ev: Event) => {
    const input = ev.currentTarget as HTMLInputElement
    const f = input.files?.[0]
    input.value = ''
    f?.text().then((t) => {
      const parsed: unknown = JSON.parse(t)
      if (!isLogFile(parsed)) throw new Error('not a log')
      store.replace(mergeLogs(store.file(), parsed, true).file)
      toast(`Imported ${parsed.records.length} sessions from your Mac.`)
      finish(false)
    }).catch(() => toast("That file isn't a Kettlebell Buddy log.json."))
  }

  return (
    <div class="layer" role="dialog" aria-label="Set up Kettlebell Buddy">
      <div class="layer-inner">
        <div class="row" style={{ gap: 8 }} aria-label={`Step ${step + 1} of ${steps.length}`}>
          {steps.map((_, i) => (
            <span style={{ display: 'inline-block', width: 12, height: 12, borderRadius: 3, background: i === step ? 'var(--signal)' : i < step ? 'var(--ink)' : 'var(--hair)' }} />
          ))}
          <Caps>{step + 1} / {steps.length} · {steps[step]}</Caps>
        </div>

        {step === 0 && (
          <>
            <h1 class="title-lg">short kettlebell sessions, coached on your phone.</h1>
            <p class="soft" style={{ fontSize: 19 }}>a 3D demo, spoken cues and timers for every set, and a plan that adapts to how your body feels. two quick questions first; you can change every answer later in plan.</p>
            {inSafariOnIPhone() && (
              <div class="card stack">
                <Caps tone="ink">On iPhone: add it to your home screen first</Caps>
                <p class="small">Tap Share, then Add to Home Screen, and set it up from the home screen icon. That copy keeps its own data, separate from Safari, and Safari may clear a site's data after a week without visits.</p>
              </div>
            )}
            <div class="display stack">
              <Caps tone="screen">already use the mac app?</Caps>
              <p style={{ color: 'var(--screen-soft)' }}>Bring in its log.json to carry on with the same plan, weights and history. The Mac app keeps a copy in iCloud Drive › Kettlebell Buddy.</p>
              <label class="key wide" style={{ position: 'relative' }}>
                import from my mac…
                <input type="file" accept=".json,application/json" onChange={importMac} style={{ position: 'absolute', inset: 0, opacity: 0, cursor: 'pointer' }} />
              </label>
            </div>
          </>
        )}

        {step === 1 && (
          <>
            <h1 class="title-lg">which kettlebell do you have?</h1>
            <div class="stack">
              <Key wide size="big" selected={e.kind === 'adjustable'} onClick={() => store.updateSettings((x) => ({ ...x, equipment: { ...x.equipment, kind: 'adjustable' } }))}>
                <span class="choice">adjustable bell<small>Yes4All, 7.8 to 40 lb</small></span>
              </Key>
              <Key wide size="big" selected={e.kind === 'separate'} onClick={() => store.updateSettings((x) => ({ ...x, equipment: { ...x.equipment, kind: 'separate' } }))}>
                <span class="choice">separate bells<small>any set, in lb or kg</small></span>
              </Key>
            </div>
            {e.kind === 'separate' && (
              <div class="card stack">
                <Segmented label="Unit" value={e.unit} options={[['lb', 'lb'], ['kg', 'kg']]}
                  onChange={(u: Unit) => store.updateSettings((x) => ({ ...x, equipment: convertEquipment(x.equipment, u) }))} />
                <Caps>Tap the bells you have</Caps>
                <div class="row-wrap">
                  {[...new Set([...lib.kettlebell.commonSizes[e.unit], ...e.bells])].sort((a, b) => a - b).map((w) => {
                    const owned = e.bells.includes(w)
                    return (
                      <Key size="small" tone={owned ? 'ink' : 'plain'} aria-pressed={owned}
                        onClick={() => store.updateSettings((x) => ({ ...x, equipment: { ...x.equipment, bells: owned ? x.equipment.bells.filter((b) => b !== w) : [...x.equipment.bells, w] } }))}>
                        {w} {e.unit}
                      </Key>
                    )
                  })}
                </div>
                <p class="soft small">{e.bells.length ? 'Sessions tell you which bell to pick up.' : 'Pick at least one. More bells can be added in Plan.'}</p>
              </div>
            )}
          </>
        )}

        {step === 2 && (
          <>
            <h1 class="title-lg">when do you train?</h1>
            <p class="soft">Your day is planned as short sessions at these times: strength, mobility and technique, in turn.</p>
            <div class="row-wrap">
              {dayOrder.map((d) => {
                const on = s.trainingDays.includes(d)
                return (
                  <Key size="small" tone={on ? 'ink' : 'plain'} aria-pressed={on} aria-label={dayNames[d - 1]}
                    onClick={() => store.updateSettings((x) => ({ ...x, trainingDays: on ? x.trainingDays.filter((t) => t !== d) : [...x.trainingDays, d] }))}>
                    {dayNames[d - 1].slice(0, 3)}
                  </Key>
                )
              })}
            </div>
            <div class="card stack">
              <label class="spread"><span>Every</span>
                <select class="field inline" value={s.intervalMinutes} onChange={(ev) => store.updateSettings((x) => ({ ...x, scheduleMode: 'repeating', intervalMinutes: +ev.currentTarget.value }))}>
                  {intervals.map((m) => <option value={m}>{duration(m)}</option>)}
                </select>
              </label>
              <label class="spread"><span>From</span>
                <select class="field inline" value={s.startMinute} onChange={(ev) => store.updateSettings((x) => ({ ...x, scheduleMode: 'repeating', startMinute: +ev.currentTarget.value }))}>
                  {Array.from({ length: 36 }, (_, i) => 5 * 60 + i * 30).map((m) => <option value={m}>{timeText(m)}</option>)}
                </select>
              </label>
              <label class="spread"><span>Until</span>
                <select class="field inline" value={s.endMinute} onChange={(ev) => store.updateSettings((x) => ({ ...x, scheduleMode: 'repeating', endMinute: +ev.currentTarget.value }))}>
                  {Array.from({ length: 48 }, (_, i) => i * 30).filter((m) => m >= s.startMinute + 30).map((m) => <option value={m}>{timeText(m)}</option>)}
                </select>
              </label>
            </div>
            <p class="soft small">{slotTimes().length} sessions a day, 2 to 5 minutes each.</p>
          </>
        )}

        {step === 3 && (
          <>
            <h1 class="title-lg">you're set.</h1>
            <p class="soft" style={{ fontSize: 19 }}>open the app whenever you have a few minutes: today's next session is at the top. the first one starts with a quick check-in on how your body feels.</p>
            <div class="display stack">
              <Caps tone="screen">add it to your home screen</Caps>
              <p style={{ color: 'var(--screen-soft)' }}>iPhone: Share › Add to Home Screen. Android: ⋮ › Install app. It then opens full screen and works offline.</p>
            </div>
          </>
        )}

        <div class="layer-foot">
          {step === 0 && <Key tone="signal" size="big" wide onClick={() => setStep(1)}>set it up</Key>}
          {(step === 1 || step === 2) && (
            <Key tone="signal" size="big" wide disabled={step === 2 && s.trainingDays.length === 0} onClick={() => setStep(step + 1)}>next</Key>
          )}
          {step === 3 && (
            <>
              <Key tone="signal" size="big" wide onClick={() => finish(true)}>try a 1-minute session now</Key>
              <Key wide onClick={() => finish(false)}>go to today</Key>
            </>
          )}
          {step > 0 && <Key wide onClick={() => setStep(step - 1)}>back</Key>}
        </div>
      </div>
    </div>
  )
}
