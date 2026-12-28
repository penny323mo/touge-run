// Drive only through the same controls as a player. Each run uses a new context.
const { chromium, devices } = require('playwright')
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const [base, dir, mode = 'normal'] = process.argv.slice(2)
const viewport = { width: 844, height: 390 }
const data = { mode, viewport, steps: [], errors: [] }

async function replay(browser) {
  const p = await browser.newPage({
    ...devices['iPhone 13'], viewport, screen: viewport, deviceScaleFactor: 3,
  })
  if (mode === 'storage-denied') {
    await p.addInitScript(() => {
      for (const method of ['setItem', 'getItem', 'removeItem']) {
        const prev = Storage.prototype[method]
        Storage.prototype[method] = function (key, ...args) {
          if (key === 'touge-touch-fade') throw new DOMException('storage denied', 'SecurityError')
          return prev.call(this, key, ...args)
        }
      }
    })
  }
  p.on('pageerror', (e) => data.errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|CONTEXT_LOST/i.test(m.text()))
      data.errors.push(m.text().slice(0, 200))
  })
  const cd = await p.context().newCDPSession(p)
  const touch = (type, ...touchPoints) => cd.send('Input.dispatchTouchEvent', { type, touchPoints })
  const wait = (predicate) => p.waitForFunction(predicate, null, { timeout: 10000 })
  const tap = (x, y) => p.touchscreen.tap(x, y)
  const road = async (query) => {
    await p.goto(base + '?' + query + '&car=gt&ghost=0', { waitUntil: 'domcontentloaded', timeout: 90000 })
    await p.waitForFunction(() => window.__tougeRun?.race?.phase === 'RUNNING' &&
      !window.__tougeRun.paused && !document.querySelector('#launch'), null, { timeout: 90000 })
  }
  const read = async (name) => {
    const state = await p.evaluate(() => {
      const { input, touch, race, paused, build, track } = window.__tougeRun
      return { input, touch, paused, ms: race.time_ms, built: build.built_utc, track }
    })
    console.log(name, state.ms, state.touch.transparency, state.touch.fingers,
      state.input.steer, state.input.throttle, state.input.drift)
    data.steps.push({ name, ...state })
    await p.screenshot({ path: path.join(dir, name + '.png'), scale: 'css' })
    return state
  }
  const panel = async () => {
    await tap(807, 32)
    await wait(() => window.__tougeRun.paused)
    await tap(500, 101)
    await wait(() => window.__tougeRun.touch.fading)
  }
  const drag = async (from, to) => {
    const point = (x) => ({ id: 5, x, y: 85 })
    await touch('touchStart', point(from))
    for (let i = 1; i <= 10; i++) {
      await touch('touchMove', point(Math.round(from + (to - from) * i / 10)))
      await p.waitForTimeout(25)
    }
    await touch('touchEnd')
    await p.waitForTimeout(150)
  }
  const inputs = async (label) => {
    const gas = { id: 1, x: 771, y: 312 }
    const stick = { id: 2, x: 93, y: 307 }
    const hand = { id: 3, x: 697, y: 229 }
    await touch('touchStart', gas)
    await touch('touchStart', gas, stick)
    await touch('touchStart', gas, stick, hand)
    await touch('touchMove', gas, { ...stick, x: 38 }, hand)
    await wait(() => window.__tougeRun.touch.fingers === 3)
    const held = await read(label)
    await touch('touchEnd')
    await wait(() => window.__tougeRun.touch.fingers === 0)
    return held
  }
  try {
    await road('lang=zh&track=TRK-04&time=dawn')
    assert.equal((await read('initial')).touch.transparency, 75)
    await panel()
    const t0 = (await read('open')).ms
    await drag(526, 637)
    await read('full')
    const gas = { id: 7, x: 771, y: 312 }
    await touch('touchStart', gas)
    await p.waitForTimeout(170)
    const isolated = await read('preview')
    await touch('touchEnd')
    assert.equal(isolated.ms, t0)
    assert.equal(isolated.touch.fingers, 0)
    assert.equal(isolated.input.throttle, 0)
    await tap(658, 32)
    await wait(() => !window.__tougeRun.touch.fading)
    assert.equal((await read('saved')).touch.transparency, 100)
    await tap(422, 159)
    await wait(() => !window.__tougeRun.paused)
    await read('hidden')
    const held = await inputs('three')
    assert.equal(held.input.throttle, 1)
    assert.ok(held.input.steer < -0.7)
    assert.equal(held.input.drift, true)
    assert.equal(held.touch.transparency, 100)
    const released = await read('released')
    assert.equal(released.input.throttle, 0)
    assert.equal(released.input.drift, false)
    await road('lang=en&track=TRK-03&time=day')
    assert.equal((await read('changed')).touch.transparency, 100)
    await panel()
    await drag(631, 210)
    await tap(658, 32)
    await wait(() => !window.__tougeRun.touch.fading)
    if (mode === 'storage-denied') await p.waitForTimeout(3000)
    await road('lang=zh&track=TRK-01&time=dusk')
    assert.equal((await read('reload')).touch.transparency, 0)
    assert.deepEqual(data.errors, [])
    data.pass = true
    console.log('PASS', mode)
  } catch (e) {
    await read('failure').catch(() => {})
    throw e
  } finally {
    fs.writeFileSync(path.join(dir, 'touch.json'), JSON.stringify(data, null, 2) + '\n')
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser = await chromium.launch({ channel: 'chromium', headless: true })
  try { await replay(browser) } finally { await browser.close() }
})().catch((e) => { console.error(e); process.exitCode = 1 })
