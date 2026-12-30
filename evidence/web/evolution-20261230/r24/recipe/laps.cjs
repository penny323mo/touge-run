// Measure browser rAF intervals from GO through the published FINISHED state.
// No screenshot, recording or busy polling from the host during a timed lap.
const { chromium, webkit, devices } = require('playwright'),
  fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [url, dir, ...scenes] = process.argv.slice(2)
const car = process.env.REPLAY_CAR || 'gt'
const engine = process.env.LAP_DEVICE || 'webkit'
assert(['webkit', 'chromium'].includes(engine))
assert(['gt', 'coupe', 'muscle', 'sedan', 'tofu', 'hyper', 'pod', 'liner'].includes(car))
if (!['localhost', '127.0.0.1'].includes(new URL(process.argv[2]).hostname)) throw Error('Local game only')
const viewport = { width: 844, height: 390 }
const tracks = { guiaWet:['15','night','rain'],guiaDusk:['15','dusk','clear'],macau:['15','day','clear'],ring:['10','day','clear'],  wood: ['02','day','clear'],
  day: ['01', 'day', 'clear'],
  night: ['04', 'night', 'rain'],
  city: ['04', 'day', 'clear'],
  white: ['03', 'day', 'clear'],
  dawn: ['01', 'dawn', 'clear'],
  cedar: ['13', 'night', 'rain'],
  fog: ['07', 'dusk', 'rain'],
  lead: ['01', 'dusk', 'clear', 'chase=2'],
  chase: ['01', 'day', 'clear', 'chase=1'],
  duel: ['01', 'dusk', 'clear', 'vs=2'],
  traffic: ['02', 'day', 'clear', 'traffic=1'],
  sunflow: ['01', 'dusk', 'clear', 'traffic=1'],
  rainflow: ['02', 'day', 'rain', 'traffic=1'],
  darkflow: ['04', 'night', 'rain', 'traffic=1'],
  sunset: ['01', 'dusk', 'clear'],
  coast: ['06', 'dusk', 'clear'],
  classicDusk: ['05', 'dusk', 'clear'],
  podDusk: ['04', 'dusk', 'clear'],
}
function measure(raw) {
  const sorted = raw.slice().sort((a, b) => a - b)
  const mean = (a) => a.reduce((s, v) => s + v, 0) / a.length
  const q = (p) => sorted[Math.ceil(p * raw.length) - 1]
  const low = sorted.slice(-Math.ceil(sorted.length * 0.01))
  const round = (x) => Math.round(x * 100) / 100
  return Object.fromEntries(
    Object.entries({
      frames: raw.length,
      avgFPS: 1000 / mean(raw),
      low1FPS: 1000 / mean(low),
      mean: mean(raw),
      median: q(0.5),
      p95: q(0.95),
      p99: q(0.99),
      max: q(1),
      over25: raw.filter((v) => v > 25).length,
      over33: raw.filter((v) => v > 33.33).length,
      over50: raw.filter((v) => v > 50).length,
    }).map(([k, v]) => [k, round(v)]),
  )
}
async function one(browser, scene) {
  const tag = scene.replace(/[0-9]+$/, '')
  const [id, time, weather, more] = tracks[tag]
  const p = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: engine === 'chromium' ? 2 : 3,
  })
  const errors = []
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 180))
  })
  p.on('response', (r) => {
    if (r.status() >= 400) errors.push([new URL(r.url()).pathname, r.status()])
  })
  await p.addInitScript(() => {
    for (const name of ['compileShader', 'linkProgram', 'texImage2D', 'texSubImage2D']) {
      const proto = WebGL2RenderingContext.prototype,
        fn = proto[name]
      proto[name] = function (...args) {
        if (window.monitor) window.monitor[name].push(Math.round(performance.now() - window.monitor.t0))
        return fn.apply(this, args)
      }
    }
  })
  const query =
    '?track=TRK-' +
    id +
    '&car=' +
    car +
    '&auto=1&ghost=0&lang=zh&time=' +
    time +
    '&weather=' +
    weather +
    (more ? '&' + more : '')
  await p.goto(url + query, { waitUntil: 'domcontentloaded', timeout: 75000 })
  await p.waitForFunction(
    () =>
      window.__tougeRun?.race?.phase === 'RUNNING' &&
      !window.__tougeRun.paused &&
      !document.querySelector('#launch'),
    null,
    { timeout: 60000 },
  )
  const d = await p.evaluate(async () => {
    const state = () => window.__tougeRun
    const t0 = performance.now(),
      initial = state()
    const trace = (window.monitor = {
      t0,
      compileShader: [],
      linkProgram: [],
      texImage2D: [],
      texSubImage2D: [],
    })
    const nearby = [],
      dt = [],
      stats = [],
      scales = [],
      stalls = []
    let last,
      t = 0,
      covered = false,
      lastScale = -1,
      prev = null
    await new Promise((done) => {
      const tick = () => {
        const n = performance.now(),
          s = state()
        if (last !== undefined) {
          dt.push(n - last)
          if (n - last > 50) stalls.push([n - t0, n - last, s.run.progress])
        }
        last = n
        if (s !== prev) {
          prev = s
          if (s.nearby?.length) nearby.push([s.race.time_ms, s.nearby])
          if (n - t0 >= t) {
            stats.push([
              s.race.time_ms,
              s.run.progress,
              s.telemetry.speed_kmh,
              s.telemetry.wall_hits,
              s.perf,
              s.quality,
            ])
            t = n - t0 + 1000
          }
          if (s.quality.render_scale !== lastScale) {
            scales.push([n - t0, s.quality])
            lastScale = s.quality.render_scale
          }
          covered ||= s.weather.sheltered
        }
        if (s.race.phase === 'FINISHED' || n - t0 > 340000) done()
        else requestAnimationFrame(tick)
      }
      requestAnimationFrame(tick)
    })
    const r = state()
    window.monitor = null
    // Keep the results transition separate from GO-to-flag stats. A font
    // upload should not hide just beyond the telemetry update boundary.
    const after = []
    await new Promise((done) => {
      const mark = last
      const tick = () => {
        const n = performance.now()
        after.push(n - last)
        last = n
        if (n - mark >= 1600) done()
        else requestAnimationFrame(tick)
      }
      requestAnimationFrame(tick)
    })
    return {
      startedUtcMs: performance.timeOrigin + t0,
      after,
      build: r.build.built_utc,
      track: r.track,
      car: r.car,
      first: initial.quality,
      final: r.quality,
      nearby,
      finishedNearby: r.nearby,
      scales,
      race: r.race,
      perf: r.perf,
      drift: r.drift,
      versus: r.versus,
      traffic: r.traffic,
      wallHits: r.telemetry.wall_hits,
      covered,
      canvas: [document.querySelector('#canvas').width, document.querySelector('#canvas').height],
      goMs: t0,
      marks: performance
        .getEntriesByType('mark')
        .filter((m) => m.name.startsWith('touge-'))
        .map((m) => [m.name, Math.round(m.startTime)]),
      trace,
      stalls,
      stats,
      dt,
    }
  })
  d.measure = measure(d.dt)
  d.afterMeasure = measure(d.after)
  d.errors = errors
  d.query = query
  d.browser = browser.version()
  d.engine = engine
  fs.writeFileSync(path.join(dir, scene + '.json'), JSON.stringify(d))
  console.log(
    scene,
    d.build,
    d.race.phase,
    d.race.time_ms,
    JSON.stringify(d.measure),
    'scales',
    d.scales.length,
    'links',
    d.trace.linkProgram.length,
    'errors',
    errors.length,
  )
  await p.waitForTimeout(800)
  await p.screenshot({ path: path.join(dir, scene + '-finish.jpg'), quality: 97, scale: 'css' })
  await p.close()
  assert.deepEqual(errors, [])
  assert.equal(d.car, car)
  if (d.finishedNearby) assert.deepEqual(d.finishedNearby, [])
  if (d.race.progress !== undefined && !(d.versus.chase?.escaped && !d.versus.chase?.lead))
    assert.equal(d.race.progress, 1)
  // Only the archived public build predates the nearby-car HUD stream.
  // Verify its identity before accepting the legacy signals alone.
  const legacy = d.build === '2026-12-19T03:36:43Z' && ['duel', 'traffic'].includes(tag)
  if (legacy) {
    const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', url))).json()
    assert.equal(manifest.build_sha256, 'abed0f645743583bae03e0797226795024f766ac991c3fd0d5e174a9974fe7c4')
    assert.equal(manifest.built_utc, d.build)
    assert.equal(d.finishedNearby, undefined)
  }
  if (tag === 'duel') {
    assert(d.versus.on && !d.versus.chase.on && d.versus.rival)
    assert(legacy || d.nearby.length > 0)
  }
  if (tag === 'lead' || tag === 'chase')
    assert(d.versus.on && d.versus.chase.on && d.versus.chase.lead === (tag === 'lead'))
  if (['traffic', 'sunflow', 'rainflow', 'darkflow'].includes(tag)) {
    assert(d.traffic.on && d.traffic.cars > 0)
    assert(legacy || d.nearby.length > 0)
    if (engine === 'webkit' && car === 'gt' && d.traffic.goal_notice !== undefined) {
      // The standard GT drives past the first target in a fresh context. Results
      // glyphs can be uploaded before FINISHED reaches the telemetry bridge.
      assert(d.traffic.target > 0 && d.traffic.clean >= d.traffic.target, 'no clean pass target reached')
      const end = d.dt.reduce((total, interval) => total + interval, 0) - 500
      for (const method of ['texImage2D', 'texSubImage2D', 'compileShader', 'linkProgram'])
        assert.deepEqual(d.trace[method].filter((ms) => ms < end), [], method + ' while driving ' + tag)
    }
  }
  assert.equal(d.race.phase, 'FINISHED')
  assert.equal(d.track, 'TRK-' + id)
  assert.equal(d.race.valid, false)
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser =
    engine === 'chromium' ? await chromium.launch({ channel: 'chromium' }) : await webkit.launch({executablePath:process.env.WK})
  try {
    for (const s of scenes) await one(browser, s)
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
