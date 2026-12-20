// Exercise the shipped launch controls and Godot canvas via actual WebKit taps.
// No saved state is injected. Each case has a fresh, temporary browser context.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...only] = process.argv.slice(2)
if (!['127.0.0.1', 'localhost'].includes(new URL(base).hostname)) throw Error('Local game only')
const sizes = {
  phone: [844, 390],
  compact: [667, 375],
  wide: [932, 430],
  fold: [951, 668],
  square: [668, 902],
}
const tests = ['saved', 'download', 'cancel', 'compact', 'wide', 'fold', 'square', 'desktop', 'rally']
async function run(browser, key) {
  const [width, height] = sizes[key] || sizes.phone
  const viewport = key === 'desktop' ? { width: 1280, height: 720 } : { width, height }
  const device =
    key === 'desktop'
      ? {}
      : { ...devices['iPhone 13'], deviceScaleFactor: width > 900 || height > 800 ? 2 : 3 }
  const p = await browser.newPage({ ...device, viewport, screen: viewport })
  const shots = {},
    errors = [],
    requests = []
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 200))
  })
  const go = (q) => p.goto(base + '?' + q, { waitUntil: 'domcontentloaded', timeout: 60000 })
  const tap = async (x, y) => {
    await p.touchscreen.tap(x, y)
    await p.waitForTimeout(260)
  }
  const waitRace = async () =>
    p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 40000 },
    )
  const shot = async (name) => {
    await p.screenshot({ path: path.join(dir, key + '-' + name + '.jpg'), quality: 96, scale: 'css' })
    return (shots[name] = await p.evaluate(() => {
      const x = window.__tougeRun
      return {
        track: x?.track,
        reverse: x?.reverse,
        controls: x?.controls,
        coach: x?.coach,
        touch: x?.touch,
        feedback: x?.corner_exit,
        fx: x?.tyre_fx,
        valid: x?.race?.valid,
        race: x?.race?.phase,
        ms: x?.race?.time_ms,
        menu: x?.menu,
      }
    }))
  }
  const settings = async () => {
    await go('lang=en')
    await p.locator('[data-launch=settings]').tap({ timeout: 15000 })
    await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 40000 })
    await p.waitForTimeout(600)
  }
  try {
    if (key === 'saved') {
      await settings()
      await shot('settings')
      await tap(177, 94)
      await tap(376, 94)
      await tap(390, 190)
      await shot('selection')
      await tap(647, 242)
      await tap(127, 30)
      await shot('layout')
      await tap(710, 34)
      await p.waitForTimeout(1450)
      await go('lang=en&track=TRK-01&car=gt&auto=1&ghost=0')
      await waitRace()
      const state = await shot('reopen')
      assert.equal(state.controls.steer_level, 5)
      assert.equal(state.controls.brake_level, 5)
      assert.equal(state.controls.auto_gas, false)
      assert.equal(state.coach.line, false)
      assert.equal(state.touch.left_pedals, true)
      await p.waitForFunction(() => window.__tougeRun?.race?.time_ms >= 8550)
      const lap = await shot('silent')
      assert.equal(lap.fx.exit_sounds, 0)
      assert(lap.feedback.best > 0)
    } else if (key === 'download' || key === 'cancel') {
      let fail = true
      await p.route('**/packs/**/*.pck', async (route) => {
        requests.push({ file: path.basename(route.request().url()), fail })
        if (fail) await route.fulfill({ status: 503, body: 'try again' })
        else await route.continue()
      })
      await go('lang=' + (key === 'cancel' ? 'en' : 'zh') + '&track=TRK-04&dir=rev&car=gt')
      await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 35000 })
      await p.waitForTimeout(1350)
      await shot('failure')
      assert(requests.length > 0)
      fail = false
      if (key === 'download') {
        await tap(733, 344)
        await waitRace()
        const x = await shot('retry')
        assert.equal(x.track, 'TRK-04')
        assert.equal(x.reverse, true)
        assert(requests.some((q) => !q.fail))
      } else {
        await tap(617, 342)
        await p.waitForTimeout(1450)
        await shot('back')
        assert(!shots.back.race)
      }
    } else {
      if (sizes[key]) {
        await settings()
        await shot('settings')
      }
      const params = key === 'rally' ? 'track=TRK-01&rally=1&seed=47829' : 'track=TRK-01&ghost=1'
      await go('lang=en&car=gt&auto=1&' + params)
      await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 35000 })
      await p.waitForTimeout(280)
      await shot('brief')
      await p.waitForFunction(
        () => window.__tougeRun?.race?.phase === 'COUNTDOWN' && !window.__tougeRun.paused,
        null,
        { timeout: 12000 },
      )
      await p.waitForTimeout(475)
      await shot('start')
      await waitRace()
      await shot('go')
      await p.waitForFunction(() => window.__tougeRun?.race?.time_ms >= 8360)
      await shot('exit')
    }
    assert.deepEqual(errors, [])
    console.log('PASS', key)
  } catch (e) {
    console.log('FAILED', key, e.message.slice(0, 180), errors.slice(0, 2))
    await shot('error')
    process.exitCode = 1
  } finally {
    fs.writeFileSync(
      path.join(dir, key + '.json'),
      JSON.stringify({ viewport, shots, errors, requests }, null, 2),
    )
    await p.context().close()
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const b = await webkit.launch()
  try {
    for (const k of only.length ? only : tests) await run(b, k)
  } finally {
    await b.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
