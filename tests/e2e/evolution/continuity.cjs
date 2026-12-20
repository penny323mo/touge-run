// A single web game session across real finish screens, retries and course
// changes. Sampling process resources is kept separate from frame pacing.
const { chromium, devices } = require('playwright')
const { execFileSync } = require('node:child_process')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const [origin, folder] = process.argv.slice(2)
const viewport = { width: 844, height: 390 }
assert(['localhost', '127.0.0.1'].includes(new URL(origin).hostname))
const dest = (suffix) => path.join(folder, suffix)

async function run() {
  fs.mkdirSync(folder, { recursive: true })
  assert(!fs.existsSync(dest('session.json')))
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', origin))).json()
  const browser = await chromium.launch({ channel: 'chromium' })
  const run = {
    hash: manifest.build_sha256,
    browser: browser.version(),
    viewport,
    dpr: 2,
    query: '?track=TRK-01&car=coupe&auto=1&ghost=0&lang=zh&time=day&weather=clear',
    errors: [],
    packs: [],
    samples: [],
    games: [],
  }
  const checkpoint = () => fs.writeFileSync(dest('session.json'), JSON.stringify(run, null, 2) + '\n')
  try {
    const p = await browser.newPage({
      ...devices['iPhone 13'],
      viewport,
      screen: viewport,
      deviceScaleFactor: run.dpr,
    })
    p.on('pageerror', (e) => run.errors.push(e.message))
    p.on('console', (m) => {
      if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
        run.errors.push(m.text().slice(0, 180))
    })
    p.on('response', (r) => {
      const url = new URL(r.url())
      if (r.status() >= 400) run.errors.push([url.pathname, r.status()])
      if (url.pathname.endsWith('.pck')) run.packs.push([url.pathname, r.status()])
    })
    const driver = await browser.newBrowserCDPSession()
    const cdp = await p.context().newCDPSession(p)
    const shot = (name) => p.screenshot({ path: dest(name + '.jpg'), quality: 95, scale: 'css' })
    const snapshot = async (index, label) => {
      const state = await p.evaluate(() => {
        const r = window.__tougeRun
        const gl = document.querySelector('#canvas').getContext('webgl2')
        const ext = gl.getExtension('WEBGL_debug_renderer_info')
        return {
          now: performance.now(),
          origin: performance.timeOrigin,
          renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'unknown',
          contextLost: gl.isContextLost(),
          build: r.build.built_utc,
          car: r.car,
          track: r.track,
          ms: r.race.time_ms,
          phase: r.race.phase,
          valid: r.race.valid,
          speed: r.telemetry.speed_kmh,
          best: r.best_ms,
          quality: r.quality,
        }
      })
      const processes = (await driver.send('SystemInfo.getProcessInfo')).processInfo
        .filter((ps) => ['renderer', 'GPU'].includes(ps.type))
        .map((ps) => ({
          type: ps.type,
          cpuSeconds: ps.cpuTime,
          rssKiB: Number(
            execFileSync('/bin/ps', ['-p', String(ps.id), '-o', 'rss='])
              .toString()
              .trim(),
          ),
        }))
      const heap = await cdp.send('Runtime.getHeapUsage')
      const dom = await cdp.send('Memory.getDOMCounters')
      run.samples.push({ index, label, ...state, processes, heap, dom })
      checkpoint()
      assert.equal(state.origin, run.samples[0].origin)
      assert.equal(state.build, manifest.built_utc)
      assert.equal(state.car, 'coupe')
      assert(!state.contextLost)
      assert.deepEqual(run.errors, [])
      return state
    }
    const wait = async (track, phase, ms) =>
      p.waitForFunction(
        ([target, stage, min]) => {
          const d = window.__tougeRun
          return (
            d?.track === target &&
            d.race.phase === stage &&
            d.race.time_ms >= min &&
            !d.paused &&
            !document.querySelector('#launch')
          )
        },
        [track, phase, ms],
        { timeout: phase === 'FINISHED' ? 210000 : 60000, polling: 125 },
      )
    try {
      await p.goto(origin + run.query, { waitUntil: 'domcontentloaded', timeout: 70000 })
      for (let index = 1; index <= 6; index++) {
        const track = 'TRK-0' + Math.ceil(index / 2)
        const action = index === 1 ? 'start' : index % 2 ? 'next' : 'retry'
        const mark = await p.evaluate(() => performance.now())
        if (index !== 1) await p.touchscreen.tap(action === 'retry' ? 310 : 422, 283)
        await wait(track, 'RUNNING', 500)
        const started = await snapshot(index, 'start')
        assert(started.ms < 6000)
        const go = started.now - (index === 1 ? 0 : mark)
        await wait(track, 'RUNNING', 30000)
        const middle = await snapshot(index, 'drive')
        assert(middle.speed > 0)
        await shot(index + '-driving')
        await wait(track, 'FINISHED', 30000)
        await p.waitForTimeout(2200)
        const finish = await snapshot(index, 'settled')
        await shot(index + '-finish')
        assert.equal(finish.valid, false)
        assert.equal(finish.best, started.best)
        run.games.push({ index, action, track, go, finishMs: finish.ms })
        console.log(index, action, track, Math.round(go), finish.ms)
        checkpoint()
      }
      assert.equal(run.games.length, 6)
      assert.deepEqual(run.errors, [])
      run.complete = true
    } catch (err) {
      await shot('interrupted').catch(() => {})
      throw err
    }
  } finally {
    checkpoint()
    await browser.close()
  }
}
run().catch((error) => {
  console.error(error)
  process.exitCode = 1
})
