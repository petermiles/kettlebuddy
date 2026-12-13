import { createHash } from 'node:crypto'
import { readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { join, relative } from 'node:path'
import { defineConfig, type Plugin } from 'vite'

const outDir = '../docs/app'

/** Every file in a folder, recursively, as paths relative to `root`. */
function files(dir: string, root = dir): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name)
    return statSync(path).isDirectory() ? files(path, root) : [relative(root, path)]
  })
}

/**
 * Writes sw.js after the build with the list of every built file and a version from their contents, so a new deploy
 * installs as a new cache and the app works offline from the first visit.
 */
function serviceWorker(): Plugin {
  return {
    name: 'kettlebell-service-worker',
    apply: 'build',
    closeBundle() {
      const all = files(outDir).filter((f) => f !== 'sw.js' && !f.startsWith('.'))
      const hash = createHash('sha256')
      for (const f of all.sort()) hash.update(f).update(readFileSync(join(outDir, f)))
      const template = readFileSync('src/sw.js', 'utf8')
      const sw = template
        .replace('__VERSION__', hash.digest('hex').slice(0, 12))
        .replace('__FILES__', JSON.stringify(['./', ...all.filter((f) => f !== 'index.html')]))
      writeFileSync(join(outDir, 'sw.js'), sw)
    },
  }
}

export default defineConfig({
  base: './',
  build: { outDir, emptyOutDir: true, assetsInlineLimit: 0, chunkSizeWarningLimit: 800 },
  oxc: { jsx: { runtime: 'automatic', importSource: 'preact' } },
  plugins: [serviceWorker()],
})
