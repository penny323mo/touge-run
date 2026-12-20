// Actual WebGL frames at both gates. Capture and audio runs never supply FPS.
const assert = require('node:assert/strict')
const path = require('node:path')
const fs = require('node:fs')
const { chromium, devices, webkit } = require('playwright')
const capture = require('./capture.cjs')
const [base, target, ...cases] = process.argv.slice(2)
assert(/^http:\/\/127\.0\.0\.1:\d+\/$/.test(base))
const types = { duel: 'vs=2', traffic: 'traffic=1', chase: 'chase=1', lead: 'chase=2' }
const sizes = {
  mobile: [844, 390],
  compact: [667, 375],
  fold: [951, 668],
  desktop: [1280, 720],
  film: [844, 390],
}
fs.mkdirSync(target, { recursive: true })

async function run(label, manifest) {
  const [mode, layout = 'mobile', lang = 'zh'] = label.split('-')
  const [width, height] = sizes[layout]
  const viewport = { width, height }
  const film = layout === 'film'
  const browser = film ? await chromium.launch({ channel: 'chromium' }) : await webkit.launch()
  const track = mode === 'traffic' ? 'TRK-02' : 'TRK-01'
  const time = ['duel', 'lead'].includes(mode) ? 'dusk' : 'day'
  assert(types[mode])
  const query =
    '?track=' +
    track +
    '&car=gt&auto=1&ghost=0&lang=' +
    lang +
    '&time=' +
    time +
    '&weather=clear&' +
    types[mode]
  const prefix = path.join(target, label)
  assert(!fs.existsSync(prefix + '-run.json'))
  const report = {
    label,
    viewport,
    engine: film ? 'chromium' : 'webkit',
    version: browser.version(),
    hash: manifest.build_sha256,
    query,
    snapshots: {},
    errors: [],
  }
  const p = await browser.newPage({
    ...(layout === 'desktop' ? {} : devices['iPhone 13']),
    viewport,
    screen: viewport,
    deviceScaleFactor: layout === 'desktop' ? 1 : film ? 2 : 3,
  })
  p.on('pageerror', (e) => report.errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      report.errors.push(m.text().slice(0, 150))
  })
  p.on('response', (r) => {
    if (r.status() >= 400) report.errors.push([r.status(), new URL(r.url()).pathname])
  })
  const until = (fn, arg = null, timeout = 55000) => p.waitForFunction(fn, arg, { timeout, polling: 20 })
  const ms = (t) => until((start) => window.__tougeRun?.race?.time_ms >= start, t)
  const shot = async (name) => {
    const reading = await p.evaluate(() => {
      const g = window.__tougeRun
      return {
        build: g.build.built_utc,
        track: g.track,
        car: g.car,
        quality: g.quality,
        camera: g.camera,
        race: g.race,
        paused: g.paused,
        traffic: g.traffic,
        speed: g.telemetry.speed_kmh,
        progress: g.run.progress,
      }
    })
    report.snapshots[name] = reading
    await p.screenshot({ path: prefix + '-' + name + '.jpg', quality: 97, scale: 'css' })
    assert.equal(reading.build, manifest.built_utc)
    assert.equal(reading.track, track)
    assert.equal(reading.car, 'gt')
    assert.equal(reading.race.phase, 'RUNNING')
  }
  try {
    if (film) await capture.arm(p)
    await p.goto(base + query, { waitUntil: 'domcontentloaded', timeout: 90000 })
    await until(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      90000,
    )
    if (film) {
      await p.touchscreen.tap(411, 116)
      const t = mode === 'traffic' ? 23266 : 26576
      await ms(t - 1400)
      await capture.start(p)
      await ms(t + 3300)
      await capture.save(p, prefix, query, report.errors)
    } else {
      const observeClocks = async () => {
        for (let i = 0; i < (layout === 'mobile' ? 2 : 1); i++) {
          await until((index) => {
            const race = window.__tougeRun.race
            return race.splits?.length > index && race.time_ms - race.splits[index] >= 470
          }, i)
          const name = 'cp' + (i + 1)
          await shot(name)
          const state = report.snapshots[name].race
          const dt = state.time_ms - state.splits[i]
          assert(dt >= 470 && dt < 1300)
          if (i === 0 && layout === 'compact') {
            await p.touchscreen.tap(width - 32, 31)
            await until(() => window.__tougeRun.paused, null, 5000)
            await p.waitForTimeout(1300)
            await shot('paused')
            await p.keyboard.press('Escape')
            await until(() => !window.__tougeRun.paused, null, 5000)
            await p.waitForTimeout(240)
            await shot('resumed')
          }
          await ms(state.splits[i] + 2850)
          await shot(name + '-clear')
        }
      }
      const observeTraffic = async () => {
        if (mode !== 'traffic') return
        const note = async (counter, label) => {
          await until(
            (key) => window.__tougeRun.traffic[key] > 0 || window.__tougeRun.race.phase === 'FINISHED',
            counter,
            110000,
          )
          assert(await p.evaluate((key) => window.__tougeRun.traffic[key] > 0, counter))
          await p.waitForTimeout(215)
          await shot(label)
        }
        await Promise.all([note('hits', 'contact'), note('overtakes', 'pass')])
      }
      await Promise.all([observeClocks(), observeTraffic()])
    }
    assert.deepEqual(report.errors, [])
    report.complete = true
    console.log(label, report.hash.slice(0, 8), Object.keys(report.snapshots).join(' '), 'OK')
  } catch (err) {
    await p.screenshot({ path: prefix + '-failure.jpg', quality: 97, scale: 'css' }).catch(() => {})
    throw err
  } finally {
    fs.writeFileSync(prefix + '-run.json', JSON.stringify(report, null, 2) + '\n')
    await browser.close()
  }
}
async function all() {
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  for (const label of cases) await run(label, manifest)
}
all().catch((err) => {
  console.error(err)
  process.exitCode = 1
})
