// Compare the framing of the timing reference over the same start gate.
// Drive with normal input, then use Pause > Restart to verify the clock resets.
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const { webkit, devices } = require('playwright')
const [base, dir, ...wanted] = process.argv.slice(2)
assert.equal(new URL(base).hostname, '127.0.0.1')
const sizes = { phone: [844, 390, 'zh'], compact: [667, 375, 'en'] }
async function start(browser, key, build) {
  const [width, height, lang] = sizes[key]
  const viewport = { width, height }
  const ctx = await browser.newContext({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
  })
  const p = await ctx.newPage()
  const out = path.join(dir, key)
  fs.mkdirSync(out, { recursive: true })
  const errors = [],
    shots = {}
  const query = new URLSearchParams({
    track: 'TRK-01',
    car: 'liner',
    lang,
    time: 'day',
    weather: 'clear',
    ghost: '1',
  })
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 160))
  })
  const shot = async (label) => {
    shots[label] = await p.evaluate(() => {
      const { build, car, track, telemetry, race, ghost, camera, quality, paused, controls } =
        window.__tougeRun
      return {
        built: build.built_utc,
        car,
        track,
        speed: telemetry.speed_kmh,
        pos: telemetry.pos,
        ms: race.time_ms,
        phase: race.phase,
        ghost,
        camera,
        quality,
        paused,
        controls,
      }
    })
    await p.screenshot({ path: path.join(out, label + '.jpg'), scale: 'css', quality: 98 })
    assert.equal(shots[label].built, build.built_utc)
  }
  const countdown = () =>
    p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'COUNTDOWN' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 50000 },
    )
  const waitFor = (ms) =>
    p.waitForFunction(
      (t) => window.__tougeRun?.race?.phase === 'RUNNING' && window.__tougeRun?.race?.time_ms >= t,
      ms,
      { timeout: 18000 },
    )
  try {
    await p.goto(new URL('?' + query, base).href, { waitUntil: 'domcontentloaded' })
    await countdown()
    await shot('countdown')
    await p.keyboard.down('ArrowUp')
    await waitFor(1000)
    await shot('gate')
    await waitFor(2900)
    await shot('cruise')
    await p.keyboard.up('ArrowUp')
    await p.touchscreen.tap(width - 36, 30)
    await p.waitForFunction(() => window.__tougeRun.paused, null, { timeout: 5000 })
    await p.waitForTimeout(240)
    await shot('paused')
    await p.touchscreen.tap(width / 2 - (170 * height) / 720, height / 2 + (36 * height) / 720)
    await countdown()
    await shot('restart')
    await waitFor(1030)
    await shot('still')
    assert(shots.gate.ghost.pace && shots.gate.ghost.loaded)
    assert(shots.gate.speed > 5 && shots.cruise.speed > shots.gate.speed)
    assert(shots.still.ghost.loaded && shots.still.speed < 1)
    assert.deepEqual(errors, [])
    console.log(key, shots.gate.ms, shots.gate.speed, shots.cruise.speed, shots.still.ms, errors.length)
  } catch (e) {
    await p.screenshot({ path: path.join(out, 'error.jpg'), scale: 'css', quality: 97 }).catch(() => {})
    throw e
  } finally {
    fs.writeFileSync(
      path.join(out, 'start.json'),
      JSON.stringify({ url: String(query), viewport, build: build.build_sha256, errors, shots }, null, 2),
    )
    await ctx.close()
  }
}
;(async () => {
  const browser = await webkit.launch()
  try {
    const build = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
    for (const key of wanted.length ? wanted : Object.keys(sizes)) await start(browser, key, build)
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
