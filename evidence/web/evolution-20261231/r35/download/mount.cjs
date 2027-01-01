// Open a fresh game. Stop before the next car change. Never use readback
// runs as timing evidence or conflate a floor draw with the vehicle pass.
const { chromium, webkit, devices } = require('playwright')
const fs = require('node:fs'), path = require('node:path')
const assert = require('node:assert/strict')
const [base, dest, engine, action, mode] = process.argv.slice(2)
const capture = mode === 'capture'
async function take() {
  assert(['time', 'capture'].includes(mode))
  assert(['webkit', 'chromium'].includes(engine) && ['menu', 'quick', 'early'].includes(action))
  assert.equal(new URL(base).hostname, '127.0.0.1')
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const browser = engine === 'webkit' ? await webkit.launch() : await chromium.launch({ channel: 'chromium' })
  const errors = [], packs = [], taps = {}
  const viewport = { width: 844, height: 390 }
  try {
    const page = await browser.newPage({ ...devices['iPhone 13'], deviceScaleFactor: 3, viewport, screen: viewport })
    page.on('pageerror', (e) => errors.push(e.message))
    page.on('console', (m) => {
      if (/SCRIPT ERROR|ERROR:|shader failed|shader error|WebGL: CONTEXT_LOST|GL_INVALID/i.test(m.text()))
        errors.push(m.text().slice(0, 180))
    })
    page.on('response', (r) => {
      if (r.status() >= 400) errors.push([new URL(r.url()).pathname, r.status()])
      if (r.url().endsWith('.pck')) packs.push([path.basename(r.url()), r.status()])
    })
    await page.addInitScript(require(process.cwd()+'/tests/e2e/evolution/garage-coat.cjs'), capture)
    await page.addInitScript(() => {
      const frames = []
      function tick() {
        frames.push(performance.now())
        requestAnimationFrame(tick)
      }
      requestAnimationFrame(tick)
      window.entryFrames = () => frames
    })
    await page.addInitScript(() => {
      const marks = []
      const log = console.log
      console.log = function (...args) {
        const a = args[0]
        if (typeof a === 'string' && a.includes('[packs] car_'))
          marks.push([performance.now(), a.slice(a.indexOf('[packs] car_'), a.indexOf('[packs] car_')+28)])
        return log.apply(this, args)
      }
      window.stamps = () => ({
        mounts: marks,
        downloads: performance.getEntriesByType('resource').filter((r) => r.name.endsWith('car_coupe.pck'))
          .map((r) => [r.startTime,r.responseEnd,r.decodedBodySize])
      })
    })
    await page.goto(base + '?lang=zh', { waitUntil: 'domcontentloaded' })
    await page.locator('[data-launch=mode]').click()
    await page.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 80000 })
    const scale = viewport.height / 720, w = viewport.width / scale
    const tap = async (id, x, y, wait) => {
      taps[id] = await page.evaluate(() => performance.now())
      await page.touchscreen.tap(Math.round(x * scale), Math.round(y * scale))
      await page.evaluate(
        () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(resolve)))),
      )
      if (wait) await page.waitForTimeout(wait)
    }
    const loaded = await page.evaluate(() => performance.now())
    if (action !== 'quick') await page.waitForTimeout(action === 'early' ? 340 : 900)
    await tap('mode', w / 2 - 199, 228, action === 'menu' ? 920 : 0)
    if (action !== 'early') {
      const width = Math.min(500, Math.max(400, w * 0.36))
      await tap('coupe', w - 28 - width * 0.25, 215, action === 'menu' ? 1550 : 0)
    }
    await tap('open', 110, 122, action === 'early' ? 1350 : 1550)
    const { markers, pictures, problems, frames } = await page.evaluate(() => ({
      ...window.readEntry(), frames: window.entryFrames(),
    }))
    const result = {
      engine, action, capture, version: browser.version(), commit: manifest.commit,
      build: manifest.built_utc, hash: manifest.build_sha256, viewport, loaded,
      taps, markers, frames, packs, errors, problems, ...await page.evaluate(() => window.stamps()),
    }
    for (const marker of Object.values(markers))
      marker.callback = frames.find((t) => t > marker.taskEnded)
    fs.mkdirSync(dest, { recursive: true })
    const file = path.join(dest, engine + '-' + action)
    for (const [tag, value] of Object.entries(pictures)) {
      assert(value.startsWith('data:image/png;base64,'))
      fs.writeFileSync(file + '-' + tag + '.png', Buffer.from(value.split(',')[1], 'base64'), { flag: 'wx' })
    }
    fs.writeFileSync(file + '.json', JSON.stringify(result), { flag: 'wx' })
    assert.deepEqual(errors, [])
    assert.deepEqual(problems, [])
    assert(packs.every(([, code]) => code === 200))
    if (action !== 'early') assert(packs.some(([name]) => name === 'car_coupe.pck'))
    const tags = capture ? ['floor', 'coachwork', 'paint', 'glass'] : ['floor', 'coachwork']
    for (const tag of tags) {
      const m = markers[tag]
      assert(m && m.submitted >= taps.open && m.callback > m.submitted, 'Missing full-size ' + tag)
      assert.deepEqual([m.width, m.height], [markers.floor.width, markers.floor.height])
    }
    console.log(engine, action, manifest.commit.slice(0, 8), mode,
      tags.map((t) => [t, Math.round(markers[t].submitted - taps.open), Math.round(markers[t].callback - taps.open)]))
  } finally {
    await browser.close()
  }
}
take().catch((error) => { console.error(error.message); process.exitCode = 1 })
