// Kettlebell Buddy web app service worker. The build (vite.config.ts) fills in the version and the file list.
const VERSION = '021a0aefe92a'
const FILES = ["./","assets/albert-sans-latin-BifFJOWk.woff2","assets/index-BC7yTX_7.css","assets/index-glhtHVwr.js","assets/mannequin-BkUxWLTi.js","data/library.json","data/motion/ankle_rock.json","data/motion/around_the_body.json","data/motion/bottoms_up_press.json","data/motion/calf_stretch.json","data/motion/chin_tuck.json","data/motion/cossack_lunge.json","data/motion/dead_bug_bell.json","data/motion/farmer_carry.json","data/motion/figure_8.json","data/motion/floor_press.json","data/motion/front_rack_carry.json","data/motion/goblet_reverse_lunge.json","data/motion/goblet_squat.json","data/motion/goblet_step_up.json","data/motion/goblet_thruster.json","data/motion/half_kneeling_press.json","data/motion/hamstring_stretch.json","data/motion/hand_to_hand_swing.json","data/motion/hinge_drill.json","data/motion/hip_flexor_stretch.json","data/motion/kb_clean.json","data/motion/kb_curl.json","data/motion/kb_deadlift.json","data/motion/kb_glute_bridge.json","data/motion/kb_halo.json","data/motion/kb_high_pull.json","data/motion/kb_pullover.json","data/motion/kb_snatch.json","data/motion/one_arm_swing.json","data/motion/overhead_carry.json","data/motion/overhead_triceps_extension.json","data/motion/plank_pull_through.json","data/motion/push_press.json","data/motion/quad_stretch.json","data/motion/rack_front_squat.json","data/motion/rig.json","data/motion/romanian_deadlift.json","data/motion/russian_twist.json","data/motion/scap_squeeze.json","data/motion/single_arm_row.json","data/motion/split_squat.json","data/motion/standing_cat_cow.json","data/motion/strict_press.json","data/motion/suitcase_deadlift.json","data/motion/suitcase_march.json","data/motion/sumo_deadlift.json","data/motion/sumo_squat.json","data/motion/supported_row.json","data/motion/thoracic_rotation.json","data/motion/turkish_get_up.json","data/motion/two_hand_row.json","data/motion/two_hand_swing.json","data/motion/upper_trap_stretch.json","data/motion/upright_row.json","data/motion/wall_angel.json","data/motion/windmill.json","icons/apple-touch-icon.png","icons/favicon-64.png","icons/icon-192.png","icons/icon-512.png","icons/maskable-512.png","manifest.webmanifest"]
const CACHE = `kettlebell-buddy-${VERSION}`
const PHOTOS = 'kettlebell-buddy-photos'

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(FILES)))
})

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((k) => k !== CACHE && k !== PHOTOS).map((k) => caches.delete(k)))),
  )
})

self.addEventListener('message', (event) => {
  if (event.data === 'skipWaiting') self.skipWaiting()
})

self.addEventListener('fetch', (event) => {
  const { request } = event
  if (request.method !== 'GET') return
  const url = new URL(request.url)
  // Exercise photos from free-exercise-db: kept once seen, so sessions work offline.
  if (url.hostname === 'raw.githubusercontent.com') {
    event.respondWith(
      caches.open(PHOTOS).then(async (cache) => {
        const hit = await cache.match(request)
        if (hit) return hit
        const response = await fetch(request)
        if (response.ok) cache.put(request, response.clone())
        return response
      }),
    )
    return
  }
  if (url.origin !== self.location.origin) return
  // Pages fall back to the cached app shell; everything else is the cached build.
  if (request.mode === 'navigate') {
    event.respondWith(fetch(request).catch(() => caches.match('./', { ignoreSearch: true })))
    return
  }
  event.respondWith(caches.match(request, { ignoreSearch: true }).then((hit) => hit ?? fetch(request)))
})
