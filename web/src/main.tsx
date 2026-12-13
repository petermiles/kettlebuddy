import { render } from 'preact'
import { App } from './app'
import { initLibrary } from './model/library'
import { Store } from './model/store'
import type { LibraryFile } from './model/types'
import './styles.css'

async function start() {
  const response = await fetch('data/library.json')
  initLibrary((await response.json()) as LibraryFile)
  const store = Store.load()
  // Ask the browser not to clear the log under storage pressure (granted for installed apps).
  navigator.storage?.persist?.().catch(() => {})
  render(<App store={store} />, document.getElementById('app')!)
}

/**
 * Offline support. A new version installs in the background and takes over at the next launch (never mid-session):
 * a waiting worker found at startup is activated, then the page reloads once onto it.
 */
async function registerServiceWorker() {
  if (!('serviceWorker' in navigator) || import.meta.env.DEV) return
  const registration = await navigator.serviceWorker.register('sw.js')
  if (registration.waiting && navigator.serviceWorker.controller) {
    navigator.serviceWorker.addEventListener('controllerchange', () => location.reload(), { once: true })
    registration.waiting.postMessage('skipWaiting')
  }
}

start().catch((error) => {
  document.getElementById('app')!.textContent = `Kettlebell Buddy couldn't start: ${error}`
})
registerServiceWorker().catch(() => {})
