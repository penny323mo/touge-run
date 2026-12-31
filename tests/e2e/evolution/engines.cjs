// One untouched browser session per car. The player holds the same pedal
// over the start signal, accelerates, lifts, then applies the brakes.
const { chromium, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...cars] = process.argv.slice(2)
const capture = require('./capture.cjs')
const classics = ['muscle', 'hyper', 'liner', 'coupe', 'sedan', 'pod', 'gt', 'tofu']
const catalog = [...classics, 'sprint', 'roadster', 'apex', 'vector', 'kart', 'formula', 'grandprix', 'moto']
const viewport = { width: 844, height: 390 }
assert.equal(new URL(base).hostname, '127.0.0.1')
async function one(b, car, manifest) {
  assert(catalog.includes(car))
  const p = await b.newPage({ ...devices['iPhone 13'], viewport, screen: viewport, deviceScaleFactor: 2 })
  const params = new URLSearchParams({
    car,
    track: 'TRK-01',
    lang: 'zh',
    time: 'day',
    weather: 'clear',
    ghost: 0,
  })
  const errors = [],
    packs = []
  const prefix = path.join(dir, car)
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 180))
  })
  p.on('response', (r) => {
    const name = path.basename(new URL(r.url()).pathname)
    if (r.status() >= 400) errors.push([name, r.status()])
    if (name.endsWith('.pck')) packs.push(name)
  })
  await capture.arm(p)
  try {
    await p.goto(new URL('?' + params, base).href, { waitUntil: 'domcontentloaded' })
    await p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'COUNTDOWN' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 60000 },
    )
    await p.touchscreen.tap(411, 116)
    await capture.start(p)
    const started = Date.now(),
      marks = []
    async function note(label) {
      const data = await p.evaluate(() => {
        const a = window.__tougeRun
        return {
          car: a.car,
          race: a.race.phase,
          ms: a.race.time_ms,
          speed: a.telemetry.speed_kmh,
          fx: a.tyre_fx,
        }
      })
      marks.push({ label, t: Date.now() - started, ...data })
      assert.equal(data.car, car)
    }
    const at = async (ms) =>
      p.waitForFunction(
        (t) => window.__tougeRun.race.phase === 'RUNNING' && window.__tougeRun.race.time_ms >= t,
        ms,
        { timeout: 30000 },
      )
    await note('idle')
    await p.waitForTimeout(320)
    await p.keyboard.down('ArrowUp')
    await note('rev')
    await at(0)
    await note('green')
    await at(3730)
    await p.keyboard.up('ArrowUp')
    await note('lift')
    await at(4790)
    await p.keyboard.down('ArrowDown')
    await note('brake')
    await at(5610)
    await p.keyboard.up('ArrowDown')
    await note('end')
    const { report } = await capture.save(p, prefix, params, errors)
    fs.writeFileSync(
      prefix + '-drive.json',
      JSON.stringify(
        { browser: b.version(), build: manifest.build_sha256, query: String(params), marks, packs, errors },
        null,
        2,
      ),
    )
    const top = marks.find((m) => m.label === 'lift')
    assert.equal(report.build.built_utc, manifest.built_utc)
    assert.equal(report.state, 'running')
    // The 97 kW hatch accelerates less quickly during this short drive.
    assert(top.speed > (car === 'sprint' ? 55 : 65))
    assert(top.speed > marks.at(-1).speed)
    assert.deepEqual(errors, [])
    console.log(car, marks[2].t, top.speed, top.fx?.engine_note || 'original', errors.length)
  } finally {
    await p.close()
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const b = await chromium.launch({ channel: 'chromium' })
  try {
    for (const car of cars.length ? cars : classics) await one(b, car, manifest)
  } finally {
    await b.close()
  }
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
