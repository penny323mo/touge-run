// Seven short on-road shots. Use the game's own driving, camera and audio.
// Wall-clock timing is retained for matching the two continuous takes.
// Do not collect lap performance data from an encoded run.
const { chromium, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const capture = require('./capture.cjs')
const [base, dir, ...selection] = process.argv.slice(2)
assert.equal(new URL(base).hostname, '127.0.0.1')
const viewport = { width: 844, height: 390 }
const scenes = {
  muscle: ['01', 'day', 'clear', 22, 136],
  coupe: ['06', 'dusk', 'clear', 65, 43],
  hyper: ['01', 'day', 'clear', 50, 138],
  sedan: ['02', 'day', 'clear', 50, 35],
  pod: ['04', 'dusk', 'clear', 62, 130],
  tofu: ['05', 'dusk', 'clear', 42, 137],
  liner: ['13', 'night', 'rain', 515, 34],
}
async function take(browser, manifest, car) {
  const [course, time, weather, s, orbit] = scenes[car]
  const track = 'TRK-' + course
  const params = new URLSearchParams({
    track,
    time,
    weather,
    car,
    s,
    orbit,
    lang: 'zh',
    auto: 1,
    autohold: 3.6,
    ghost: 0,
  })
  const p = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 2,
  })
  const output = path.join(dir, car)
  const errors = []
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 160))
  })
  p.on('response', (r) => {
    if (r.status() >= 400) errors.push([new URL(r.url()).pathname, r.status()])
  })
  await capture.arm(p)
  try {
    await p.goto(new URL('?' + params, base).href, { waitUntil: 'domcontentloaded' })
    await p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 75000 },
    )
    await p.touchscreen.tap(411, 116)
    // Let suspension settle. The original snapshots taken at 48–116 ms
    // were still moving vertically by 1–2 cm, even with zero wheel speed.
    await p.waitForFunction(() => window.__tougeRun.race.time_ms >= 2400)
    const start = await p.evaluate(() => {
      const { car, track, quality, weather, camera, build, race, telemetry } = window.__tougeRun
      const { width, height } = document.querySelector('canvas')
      return {
        car,
        track,
        quality,
        weather,
        camera,
        build,
        ms: race.time_ms,
        pos: telemetry.pos,
        speed: telemetry.speed_kmh,
        canvas: [width, height],
      }
    })
    assert.equal(start.build.built_utc, manifest.built_utc)
    assert.equal(start.track, track)
    assert.equal(start.car, car)
    assert.equal(start.speed, 0)
    await capture.start(p)
    await p.waitForFunction(() => window.__tougeRun?.race?.time_ms >= 10400, null, { timeout: 30000 })
    const { report } = await capture.save(p, output, params, errors)
    const end = await p.evaluate(() => window.__tougeRun.quality)
    const last = report.samples.at(-1)
    fs.writeFileSync(
      output + '-frame.json',
      JSON.stringify(
        { version: manifest.build_sha256, browser: browser.version(), start, end, query: params.toString() },
        null,
        2,
      ),
    )
    await p.screenshot({ path: output + '.jpg', quality: 98, scale: 'css' })
    assert.equal(report.state, 'running')
    assert.deepEqual(errors, [])
    assert(last.speed > 20)
    console.log(car, start.canvas.join('x'), last.ms, last.wall, last.speed, last.hits, report.state)
  } finally {
    await p.close()
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const b = await chromium.launch({ channel: 'chromium' })
  try {
    for (const car of selection.length ? selection : Object.keys(scenes)) await take(b, manifest, car)
  } finally {
    await b.close()
  }
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
