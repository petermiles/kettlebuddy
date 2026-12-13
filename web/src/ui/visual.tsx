// The 3D mannequin, start/end photos, or the short demo video, for one exercise (UI/ExerciseViews.swift).
import { useEffect, useRef, useState } from 'preact/hooks'
import type { Exercise } from '../model/types'
import { Caps, Key, Segmented } from './kit'
import type { Viewer } from './mannequin'

type Mode = '3d' | 'photos' | 'video'

export function ExerciseVisual({ exercise }: { exercise: Exercise }) {
  const [mode, setMode] = useState<Mode>('3d')
  const [speed, setSpeed] = useState(1)
  const [paused, setPaused] = useState(false)
  useEffect(() => setMode('3d'), [exercise.id])
  const modes: [Mode, string][] = [['3d', '3D']]
  if (exercise.photos) modes.push(['photos', 'photos'])
  if (exercise.video) modes.push(['video', 'video'])

  return (
    <div class="stack" style={{ gap: 8 }}>
      <div class="visual">
        {mode === '3d' && <Mannequin exercise={exercise} speed={speed} paused={paused} />}
        {mode === 'photos' && exercise.photos && <Photos dataset={exercise.photos} />}
        {mode === 'video' && exercise.video && (
          <iframe
            src={`https://www.youtube-nocookie.com/embed/${exercise.video}?autoplay=1&mute=1&loop=1&playlist=${exercise.video}&rel=0&modestbranding=1&playsinline=1`}
            title={`${exercise.name} video`}
            allow="autoplay; encrypted-media; picture-in-picture" allowFullScreen referrerpolicy="strict-origin-when-cross-origin"
          />
        )}
      </div>
      <div class="visual-controls">
        {modes.length > 1 ? <Segmented label="Show 3D figure, photos or video" value={mode} options={modes} onChange={setMode} /> : <span />}
        {mode === '3d' && (
          <div class="row" style={{ gap: 6 }}>
            <Segmented label="Animation speed" value={speed} options={[[0.25, '¼×'], [0.5, '½×'], [1, '1×']]} onChange={setSpeed} />
            <Key size="small" onClick={() => setPaused(!paused)} aria-label={paused ? 'Play animation' : 'Pause animation'}>{paused ? '▶' : '❚❚'}</Key>
          </div>
        )}
        {mode === 'photos' && <Caps>Photos: free-exercise-db</Caps>}
        {mode === 'video' && exercise.video && (
          <a class="small medium" href={`https://www.youtube.com/watch?v=${exercise.video}`} target="_blank" rel="noopener">open on youtube</a>
        )}
      </div>
      {mode === '3d' && <Caps>Drag to turn the figure · pinch to zoom</Caps>}
    </div>
  )
}

function Mannequin({ exercise, speed, paused }: { exercise: Exercise; speed: number; paused: boolean }) {
  const holder = useRef<HTMLDivElement>(null)
  const viewer = useRef<Viewer | null>(null)
  const [phase, setPhase] = useState('')
  const [failed, setFailed] = useState(false)
  const [ready, setReady] = useState(false)

  useEffect(() => {
    let disposed = false
    import('./mannequin')
      .then(async (m) => {
        const v = await m.attachViewer(holder.current!, '3D figure showing the move')
        if (disposed) return v.dispose()
        v.onPhase = setPhase
        viewer.current = v
        setReady(true)
      })
      .catch(() => setFailed(true))
    return () => {
      disposed = true
      viewer.current?.dispose()
      viewer.current = null
    }
  }, [])

  useEffect(() => {
    if (!ready) return
    let current = true
    setPhase('')
    import('./mannequin').then((m) => m.loadMotion(exercise.id)).then((motion) => {
      if (current) viewer.current?.show(motion)
    }).catch(() => setFailed(true))
    return () => {
      current = false
    }
  }, [ready, exercise.id])

  useEffect(() => {
    if (!viewer.current) return
    viewer.current.speed = speed
    viewer.current.paused = paused
  }, [speed, paused, ready])

  return (
    <>
      <div ref={holder} class="holder" />
      {failed && <div class="loading">The 3D figure couldn't load. Try photos or video.</div>}
      {!ready && !failed && <div class="loading">loading the figure…</div>}
      {phase && <div class="phase">{phase}</div>}
    </>
  )
}

/** Cross-fades between the start and end photo every couple of seconds. */
function Photos({ dataset }: { dataset: string }) {
  const [showing, setShowing] = useState(0)
  useEffect(() => {
    const id = setInterval(() => setShowing((s) => 1 - s), 1800)
    return () => clearInterval(id)
  }, [])
  const url = (i: number) => `https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/${dataset}/${i}.jpg`
  return (
    <>
      {[0, 1].map((i) => <img src={url(i)} alt={i === 0 ? 'Start position' : 'End position'} style={{ opacity: i === showing ? 1 : 0 }} />)}
      <div class="phase">{showing === 0 ? 'START' : 'END'}</div>
    </>
  )
}
