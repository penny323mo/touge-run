// Reproduce a three-finger flick via actual CDP touch contacts on an isolated local build.
const { chromium, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...cases] = process.argv.slice(2)
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
const viewport = { width: 844, height: 390 }
async function replay(browser, label) {
  const side = label === 'left' ? -1 : 1
  const p = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
  })
  const errors = []
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 200))
  })
  const c = await p.context().newCDPSession(p)
  const touch = (type, ...touchPoints) => c.send('Input.dispatchTouchEvent', { type, touchPoints })
  const shot = (name) =>
    p.screenshot({ path: path.join(dir, label + '-' + name + '.jpg'), quality: 97, scale: 'css' })
  const gas = { id: 1, x: 771, y: 312 },
    stick = { id: 2, x: 93, y: 307 },
    lock = { ...stick, x: 93 + side * 55 },
    hand = { id: 3, x: 697, y: 229 }
  try {
    await p.goto(base + '?lang=zh&track=TRK-01&car=gt&time=day&ghost=0', {
      waitUntil: 'domcontentloaded',
      timeout: 70000,
    })
    await p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 60000 },
    )
    await p.evaluate(() => {
      const start = performance.now()
      const data = (window.railTest = { samples: [], events: [], build: window.__tougeRun.build.built_utc })
      for (const name of ['touchstart', 'touchmove', 'touchend'])
        window.addEventListener(
          name,
          (e) => data.events.push([performance.now() - start, name, e.touches.length]),
          { capture: true, passive: true },
        )
      let last = null
      function read() {
        const r = window.__tougeRun,
          t = r.telemetry,
          f = r.input
        if (r !== last) {
          last = r
          data.samples.push([
            r.race.time_ms,
            t.speed_kmh,
            t.wall_hits,
            t.drift_state,
            f.steer,
            f.throttle,
            f.drift,
            t.pos[0],
            t.slip_angle_deg,
          ])
        }
        if (!data.stop) requestAnimationFrame(read)
      }
      read()
    })
    await touch('touchStart', gas, stick)
    await p.waitForTimeout(2350)
    await touch('touchStart', gas, stick, hand)
    await touch('touchMove', gas, lock, hand)
    await p.waitForTimeout(380)
    // Keep the gas down. CDP touchEnd with no points releases all fingers.
    await touch('touchMove', gas, { ...stick, x: 93 + side * 2 }, { ...hand, x: 520, y: 188 })
    await p.waitForTimeout(1360)
    await shot('after')
    await touch('touchEnd')
    await p.waitForTimeout(400)
    const d = await p.evaluate(() => {
      window.railTest.stop = true
      return window.railTest
    })
    const drifting = d.samples.filter((s) => s[6] && s[4] * side > 0.9 && s[5] === 1)
    const final = d.samples.filter((s) => s[5] === 1).at(-1)
    console.log(
      label,
      'drift',
      drifting.length,
      JSON.stringify(final),
      JSON.stringify(d.events.map((e) => [Math.round(e[0]), e[1], e[2]])),
    )
    fs.writeFileSync(path.join(dir, label + '.json'), JSON.stringify({ ...d, errors, final }, null, 2))
    assert(drifting.length > 0)
    assert(final[2] > 0 && final[4] === 0 && !final[6])
    assert.deepEqual(d.samples.at(-1).slice(4, 7), [0, 0, false])
    assert.deepEqual(errors, [])
  } finally {
    await p.close()
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser = await chromium.launch({ channel: 'chromium' })
  try {
    for (const label of cases.length ? cases : ['left', 'right']) await replay(browser, label)
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
