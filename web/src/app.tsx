import { createContext } from 'preact'
import { useContext, useEffect, useState } from 'preact/hooks'
import { dayKey } from './model/dates'
import { exercise, ids } from './model/library'
import { mobility, tailor, workoutSession, type Workout } from './model/program'
import { customSession, slotNow, type Store } from './model/store'
import type { CheckIn, CustomWorkout, Slot } from './model/types'
import { stopSpeaking } from './speech'
import { Builder } from './ui/builder'
import { CheckInScreen } from './ui/checkin'
import { HistoryTab } from './ui/history'
import { StoreContext, Toaster, useStore } from './ui/kit'
import { LibraryTab } from './ui/library'
import { Onboarding } from './ui/onboarding'
import { ProgressTab } from './ui/progress'
import { SessionFlow, type Outcome } from './ui/session'
import { SettingsTab } from './ui/settings'
import { TodayTab } from './ui/today'

type Tab = 'today' | 'progress' | 'history' | 'exercises' | 'settings'
const tabs: [Tab, string, string][] = [
  ['today', 'today', 'M4 6h16M4 12h16M4 18h10'],
  ['progress', 'progress', 'M5 19V11M12 19V5M19 19v-6'],
  ['history', 'history', 'M12 7v5l3 2M4 12a8 8 0 1 0 2.3-5.6M4 4v3h3'],
  ['exercises', 'exercises', 'M7 9a5 5 0 0 1 10 0M6 9h12v2a6 6 0 0 1-12 0z M9 20h6'],
  ['settings', 'plan', 'M4 7h10M18 7h2M4 17h4M12 17h8M14 5v4M8 15v4'],
]

/** What a session needs, built when it starts (after a check-in, so it is tailored to it). */
interface Pending {
  build: () => { slot: Slot; notes: string[] }
  /** The setup's try-it session: not logged. */
  trial?: boolean
}

type Layer =
  | { kind: 'session'; slot: Slot; notes: string[]; trial?: boolean }
  | { kind: 'checkin'; existing?: CheckIn; then?: Pending }
  | { kind: 'builder'; workout: CustomWorkout }
  | { kind: 'onboarding' }

export interface Actions {
  startSlot: (slot: Slot, day: string) => void
  startWorkout: (w: Workout) => void
  startCustom: (w: CustomWorkout) => void
  startTrial: () => void
  updateCheckIn: () => void
  openBuilder: (w: CustomWorkout) => void
}

export const ActionsContext = createContext<Actions>(null!)
export const useActions = () => useContext(ActionsContext)

function readRoute(): { tab: Tab; detail?: string } {
  const [tab, detail] = location.hash.replace(/^#\/?/, '').split('/')
  return { tab: (tabs.some(([t]) => t === tab) ? tab : 'today') as Tab, detail: detail ? decodeURIComponent(detail) : undefined }
}

export function navigate(tab: Tab, detail?: string) {
  location.hash = `#/${tab}${detail ? `/${encodeURIComponent(detail)}` : ''}`
}

export function App({ store }: { store: Store }) {
  return (
    <StoreContext.Provider value={store}>
      <Shell />
    </StoreContext.Provider>
  )
}

function Shell() {
  const store = useStore()
  const [route, setRoute] = useState(readRoute)
  const [layer, setLayer] = useState<Layer | null>(store.onboardingDone ? null : { kind: 'onboarding' })

  useEffect(() => {
    const onHash = () => {
      setRoute(readRoute())
      window.scrollTo(0, 0)
    }
    addEventListener('hashchange', onHash)
    return () => removeEventListener('hashchange', onHash)
  }, [])

  useEffect(() => {
    document.documentElement.style.overflow = layer ? 'hidden' : ''
  }, [layer])

  /** The first session of the day starts with the check-in, then runs as re-planned from it. */
  const present = (pending: Pending) => {
    if (!pending.trial && !store.checkIn(new Date())) {
      setLayer({ kind: 'checkin', then: pending })
      return
    }
    const { slot, notes } = pending.build()
    setLayer({ kind: 'session', slot, notes, trial: pending.trial })
  }

  const tailored = (session: Slot['session']) => {
    const now = new Date()
    const sessions = [session]
    const notes = tailor(sessions, store.checkIn(now), store.checkIns, [], 0)
    return { slot: slotNow(sessions[0], now), notes }
  }

  const actions: Actions = {
    startSlot: (slot, day) => {
      const today = dayKey(new Date())
      present({
        build: () => {
          const now = new Date()
          const plan = store.plan(now)
          // Earlier days' sessions run now, as an extra session today.
          if (day !== today) return { slot: slotNow(slot.session, now), notes: [] }
          return { slot: plan.slots.find((s) => s.index === slot.index) ?? slot, notes: plan.notes }
        },
      })
    },
    startWorkout: (w) => present({ build: () => tailored(workoutSession(w, store.startDate, store.progress)) }),
    startCustom: (w) => {
      const session = customSession(w)
      if (session.items.length) present({ build: () => tailored(session) })
    },
    startTrial: () => present({
      trial: true,
      build: () => ({
        slot: slotNow({ id: 'TRY', title: 'Your first minute: neck reset', kind: 'mobility', items: [mobility(exercise(ids.chinTuck))] }),
        notes: [],
      }),
    }),
    updateCheckIn: () => setLayer({ kind: 'checkin', existing: store.checkIn(new Date()) }),
    openBuilder: (workout) => setLayer({ kind: 'builder', workout }),
  }

  const finishSession = (slot: Slot, trial: boolean | undefined, outcome: Outcome) => {
    stopSpeaking()
    setLayer(null)
    if (trial || outcome.kind === 'closed') return
    if (outcome.kind === 'done') {
      store.log('done', slot, new Date(), { feedback: outcome.feedback, usedWeights: outcome.weights, extraItems: outcome.added })
    } else {
      store.log('skipped', slot, new Date(), { reason: outcome.reason })
    }
  }

  return (
    <ActionsContext.Provider value={actions}>
      <div class="app">
        <main aria-hidden={layer ? 'true' : undefined}>
          {route.tab === 'today' && <TodayTab />}
          {route.tab === 'progress' && <ProgressTab />}
          {route.tab === 'history' && <HistoryTab />}
          {route.tab === 'exercises' && <LibraryTab selected={route.detail} />}
          {route.tab === 'settings' && <SettingsTab />}
        </main>
        <nav class="tabbar" aria-label="Sections">
          {tabs.map(([t, label, path]) => (
            <button type="button" aria-current={route.tab === t ? 'page' : undefined} onClick={() => navigate(t)}>
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d={path} /></svg>
              {label}
            </button>
          ))}
        </nav>
        {layer?.kind === 'session' && (
          <SessionFlow
            slot={layer.slot} notes={layer.notes} trial={layer.trial}
            finish={(o) => finishSession(layer.slot, layer.trial, o)}
          />
        )}
        {layer?.kind === 'checkin' && (
          <CheckInScreen
            existing={layer.existing}
            close={() => setLayer(null)}
            finish={(c) => {
              store.saveCheckIn(c)
              if (layer.then) {
                const { slot, notes } = layer.then.build()
                setLayer({ kind: 'session', slot, notes })
              } else setLayer(null)
            }}
          />
        )}
        {layer?.kind === 'builder' && <Builder workout={layer.workout} close={() => setLayer(null)} />}
        {layer?.kind === 'onboarding' && (
          <Onboarding
            finish={(trial) => {
              store.completeOnboarding()
              setLayer(null)
              if (trial) actions.startTrial()
            }}
          />
        )}
        <Toaster />
      </div>
    </ActionsContext.Provider>
  )
}
