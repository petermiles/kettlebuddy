// Kettlebell Buddy web app service worker. The build (vite.config.ts) fills in the version and the file list.
const VERSION = '__VERSION__'
const FILES = __FILES__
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
