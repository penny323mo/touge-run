// A non-scoring, short approach to isolate WebGL uploads at the flag.
// Use laps.cjs separately to validate full-race frame pacing.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...modes] = process.argv.slice(2)
const options = {
  duel: 'vs=2',
  traffic: 'traffic=1',
  lead: 'chase=2',
  chase: 'chase=1',
  solo: '',
  drift: 'drift=1',
}
const viewport = { width: 844, height: 390 }
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
async function run(browser, name) {
  const page = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (msg) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(msg.text()))
      errors.push(msg.text().slice(0, 220))
  })
  const extra = options[name]
  assert.notEqual(extra, undefined)
  const query = '?track=TRK-01&time=dusk&lang=zh&car=gt&auto=1&s=1795&ghost=0&' + extra
  await page.addInitScript(() => {
    const events = (window.texEvents = []),
      gl = WebGL2RenderingContext.prototype
    for (const method of ['texImage2D', 'texSubImage2D', 'linkProgram']) {
      const original = gl[method]
      gl[method] = function (...args) {
        if (window.traceStart)
          events.push([
            Math.round(performance.now() - window.traceStart),
            method,
            ...args.slice(2, 8).map((v) => (Number.isFinite(v) ? v : null)),
          ])
        return original.apply(this, args)
      }
    }
  })
  await page.goto(base + query, { waitUntil: 'domcontentloaded', timeout: 60000 })
  await page.waitForFunction(
    () =>
      window.__tougeRun?.race?.phase === 'RUNNING' &&
      !window.__tougeRun.paused &&
      !document.querySelector('#launch'),
    null,
    { timeout: 55000 },
  )
  const result = await page.evaluate(async () => {
    const frames = [],
      t = (window.traceStart = performance.now())
    let finished,
      previous = t
    await new Promise((resolve) => {
      function frame() {
        const now = performance.now(),
          s = window.__tougeRun
        frames.push([Math.round(now - t), +(now - previous).toFixed(3), s.run.progress, s.race.phase])
        previous = now
        if (s.race.phase === 'FINISHED') finished ??= now - t
        if (now - t >= 20000 || now - t > finished + 900) resolve()
        else requestAnimationFrame(frame)
      }
      requestAnimationFrame(frame)
    })
    const { build, race, versus, traffic } = window.__tougeRun
    return { build, race, versus, traffic, frames, finished, events: window.texEvents }
  })
  const histogram = {}
  for (const [, method, format, w, h] of result.events) {
    const key = method + ' ' + format + ' ' + w + 'x' + h
    histogram[key] = (histogram[key] || 0) + 1
  }
  const worst = result.frames.toSorted((a, b) => b[1] - a[1])[0]
  console.log(
    name,
    'time/worst/at/tex',
    result.finished,
    worst[1],
    worst[0],
    JSON.stringify(histogram).slice(0, 320),
  )
  fs.writeFileSync(
    path.join(dir, name + '.json'),
    JSON.stringify({ ...result, query, histogram, worst, errors }, null, 1),
  )
  await page.screenshot({ path: path.join(dir, name + '.jpg'), scale: 'css', quality: 96 })
  await page.close()
  assert.equal(result.race.phase, 'FINISHED')
  assert.equal(result.race.valid, false)
  assert.deepEqual(errors, [])
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser = await webkit.launch()
  try {
    for (const name of modes) await run(browser, name)
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
