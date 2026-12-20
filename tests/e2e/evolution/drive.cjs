// Real WebGL frames, kept separately from pacing. Press the brake in the manual run.
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const { webkit, devices } = require('playwright')
const [base, dir, ...labels] = process.argv.slice(2)
assert(['localhost', '127.0.0.1'].includes(new URL(base).hostname))
const viewport = { width: 844, height: 390 }
const runs = {
  mountain: ['01', 'day', 'clear', 22, [2300, 5600, 7000, 9100, 11800]],
  rain: ['04', 'night', 'rain', 22, [2600, 5500, 8000, 10500]],
  tunnel: ['13', 'night', 'rain', 515, [2300, 4900, 6200, 7350, 8900, 10300, 12100, 13900]],
  sunset: ['01', 'dusk', 'clear', 22, [2000, 5100, 7200, 10200]],
  brake: ['01', 'day', 'clear', 22, [1800, 2610, 3430]],
}
// Each car is driven with real keyboard events. Capture rolling, steering,
// braking, brake release and a further acceleration in separate frames.
const cars = ['coupe', 'muscle', 'sedan', 'hyper', 'pod', 'liner', 'tofu']
for (const [i, id] of cars.entries()) {
  const [track, time, weather] = [
    ['01', 'day', 'clear'],
    ['01', 'dusk', 'clear'],
    ['04', 'night', 'rain'],
  ][i % 3]
  runs[id] = [track, time, weather, 22, [1630, 1910, 2310, 2970, 3550, 4660]]
}
async function drive(b, name) {
  const [course, time, weather, s, marks] = runs[name]
  const custom = cars.includes(name),
    car = custom ? name : 'gt'
  const q = new URLSearchParams({ lang: 'zh', track: 'TRK-' + course, car, time, weather, s, ghost: 0 })
  if (!custom && name !== 'brake') q.set('auto', 1)
  const context = await b.newContext({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
    recordVideo: { dir: path.join(process.env.TMPDIR, 'output'), size: viewport },
  })
  const p = await context.newPage(),
    vid = p.video(),
    errors = [],
    samples = []
  const entry = { query: String(q), samples, errors }
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 220))
  })
  const start = Date.now()
  try {
    await p.goto(base + '?' + q, { waitUntil: 'domcontentloaded', timeout: 60000 })
    await p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 60000 },
    )
    entry.startMs = Date.now() - start
    if (custom || name === 'brake') await p.keyboard.down('ArrowUp')
    for (const ms of marks) {
      if (custom) {
        if (ms === 1910) await p.keyboard.down('ArrowRight')
        if (ms === 2310) await p.keyboard.up('ArrowRight')
        if (ms === 2970) {
          await p.keyboard.up('ArrowUp')
          await p.keyboard.down('ArrowDown')
        }
        if (ms === 3550) {
          await p.keyboard.up('ArrowDown')
          await p.keyboard.down('ArrowUp')
        }
      }
      if (name === 'brake' && ms === 2610) {
        await p.keyboard.up('ArrowUp')
        await p.keyboard.down('ArrowDown')
      }
      if (name === 'brake' && ms === 3430) {
        await p.keyboard.up('ArrowDown')
        await p.keyboard.down('ArrowUp')
      }
      await p.waitForFunction((t) => window.__tougeRun.race.time_ms >= t, ms, { timeout: 30000 })
      const d = await p.evaluate(() => {
        const w = window.__tougeRun
        return {
          build: w.build.built_utc,
          car: w.car,
          ms: w.race.time_ms,
          pos: w.telemetry.pos,
          speed: w.telemetry.speed_kmh,
          weather: w.weather,
          input: w.input,
          controls: w.controls,
          quality: w.quality,
          camera: w.camera,
        }
      })
      samples.push({ ...d, hostMs: Date.now() - start, mark: ms })
      await p.screenshot({ path: path.join(dir, name + '-' + ms + '.jpg'), scale: 'css', quality: 98 })
      if (custom || name === 'brake')
        await p.screenshot({
          path: path.join(dir, name + '-' + ms + '-car.png'),
          clip: { x: 294, y: 179, width: 256, height: 189 },
          scale: 'device',
        })
    }
    if (custom) {
      assert(samples.every((s) => s.car === car))
      assert(samples[0].speed > 13 && samples[1].input.steer > 0)
      assert(samples[3].input.brake === 1 && samples[4].input.brake === 0)
      assert(samples[3].speed < samples[2].speed && samples[5].speed > samples[3].speed)
    }
    if (name === 'brake') assert(samples[1].input.brake === 1 && samples[2].input.brake === 0)
    if (name === 'tunnel')
      assert(samples.some((v) => v.weather.sheltered) && !samples.at(-1).weather.sheltered)
    assert.deepEqual(errors, [])
  } finally {
    fs.writeFileSync(path.join(dir, name + '.json'), JSON.stringify(entry, null, 2))
    await context.close()
    await vid.saveAs(path.join(dir, name + '.webm'))
    await vid.delete()
    console.log(name, ...samples.map((s) => s.ms + '/' + (s.weather.sheltered ? 'in' : 'out')), errors.length)
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const b = await webkit.launch()
  try {
    for (const name of labels.length ? labels : Object.keys(runs)) await drive(b, name)
  } finally {
    await b.close()
  }
})().catch((e) => {
  console.error(e.stack?.slice(0, 580))
  process.exitCode = 1
})
