// Capture the running game's own canvas + Web Audio, without a microphone or desktop access.
// These captures include the cost of video encoding. Keep them out of the lap benchmark.
const { chromium, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...chosen] = process.argv.slice(2)
assert(['localhost', '127.0.0.1'].includes(new URL(base).hostname))
const viewport = { width: 844, height: 390 }
// Dedicated motion takes use the same DPR as the six-car film. Keep
// screenshot readbacks out of these recordings and out of lap timing.
const filmOnly = process.env.FILM_ONLY === '1'
const capture = require('./capture.cjs')
const cases = {
  duel: ['TRK-01', 'dusk', 'clear', 22, 12900, [2100, 3650, 5700, 6500, 8800, 10800]],
  lead: ['TRK-01', 'day', 'clear', 22, 21400, [2000, 5200, 8900, 12100, 16500, 20200]],
  traffic: ['TRK-02', 'day', 'clear', 22, 19200, [4600, 6870, 7200, 7900, 9400, 12100, 12500, 14200, 17100]],
  chain: ['TRK-01', 'day', 'clear', 22, 25600, [8200, 13400, 17900, 18700, 19600, 21100, 23700, 24700]],
  pass: ['TRK-01', 'day', 'clear', 22, 17100, [7230, 7950, 8600, 12150, 13150, 15750]],
  wet: ['TRK-04', 'night', 'rain', 22, 11400, [6200, 8400]],
  tunnel: ['TRK-13', 'night', 'rain', 515, 12400, [3200, 6000, 10200]],
  slide: ['TRK-01', 'day', 'clear', 22, 9650, [7870, 8170, 8660, 9200]],
  hit: ['TRK-01', 'day', 'clear', 22, 9000, [3950, 4950, 6150, 8030]],
  snow: ['TRK-03', 'day', 'clear', 22, 12600, [6000, 9200]],
}
async function record(browser, label) {
  const [track, time, weather, s, duration, marks] = cases[label]
  const params = new URLSearchParams({ track, time, weather, s, lang: 'zh', ghost: 0, car: 'gt' })
  if (label === 'duel') params.set('vs', 2)
  if (label === 'lead') params.set('chase', 2)
  if (label === 'traffic') params.set('traffic', 1)
  if (label !== 'hit' && label !== 'slide') params.set('auto', 1)
  const page = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: filmOnly ? 2 : 3,
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 300))
  })
  const prefix = path.join(dir, label)
  await capture.arm(page)
  const dump = async (name) =>
    page.screenshot({ path: prefix + '-' + name + '.jpg', scale: 'css', quality: 97 })
  await page.goto(base + '?' + params, { waitUntil: 'domcontentloaded', timeout: 60000 })
  await page.waitForFunction(
    () =>
      window.__tougeRun?.race?.phase === 'RUNNING' &&
      !window.__tougeRun.paused &&
      !document.querySelector('#launch'),
    null,
    { timeout: 70000 },
  )
  await page.touchscreen.tap(411, 116)
  await capture.start(page)
  const wait = (ms) =>
    page.waitForFunction((n) => window.__tougeRun.race.time_ms >= n, ms, { timeout: 30000 })
  if (label === 'slide') {
    // A steering touch and digital pedals in the first right hander. Follow wall time
    // from the first touch, without snapping, warping or changing physics.
    const c = await page.context().newCDPSession(page)
    const touch = (type, ...touchPoints) => c.send('Input.dispatchTouchEvent', { type, touchPoints })
    const stick = { id: 2, x: 93, y: 307 }
    const steer = (v) => ({ ...stick, x: stick.x + 52.65 * (0.07 + 0.93 * Math.pow(v, 1 / 1.35)) })
    const t0 = Date.now()
    const at = (ms) => page.waitForTimeout(Math.max(0, ms - (Date.now() - t0)))
    await page.keyboard.down('ArrowUp')
    await touch('touchStart', stick)
    await at(3500)
    await page.keyboard.up('ArrowUp')
    await at(6030)
    await page.keyboard.down('ArrowUp')
    await page.keyboard.down('Space')
    await touch('touchMove', steer(0.38))
    await at(6415)
    await page.keyboard.up('Space')
    await page.keyboard.up('ArrowUp')
    await touch('touchMove', stick)
    await at(6615)
    await touch('touchMove', steer(0.045))
    await at(7417)
    await page.keyboard.down('ArrowUp')
    await at(7750)
    await touch('touchEnd')
  }
  if (label === 'hit') {
    await page.keyboard.down('ArrowUp')
    await wait(2380)
    await page.keyboard.down('ArrowRight')
    await page.keyboard.down('Space')
    await wait(2760)
    await page.keyboard.up('Space')
    await page.keyboard.up('ArrowRight')
  }
  for (const ms of filmOnly ? [] : marks) {
    await wait(ms)
    await dump(ms)
  }
  await wait(duration)
  const { report, data } = await capture.save(page, prefix, params, errors)
  const final = report.samples.at(-1)
  console.log(label, data.length, report.state, final.hits, JSON.stringify(final.exit), errors.length)
  assert.equal(report.state, 'running')
  assert.deepEqual(errors, [])
  if (filmOnly) {
    assert.equal(final.hits, 0)
    if (label === 'slide') assert(report.samples.some((s) => s.exit.active && s.exit.slide))
    if (label === 'chain') assert(report.samples.some((s) => s.exit.active && s.exit.streak >= 4))
  }
  await page.close()
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const b = await chromium.launch({ channel: 'chromium' })
  try {
    for (const name of chosen.length ? chosen : Object.keys(cases)) await record(b, name)
  } finally {
    await b.close()
  }
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
