// Exercise the actual selection screen and optional, independently fetched body packs.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...only] = process.argv.slice(2)
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
const { classics, fleet } = require('./garage-catalog.cjs')
const viewport = { width: 844, height: 390 }
;(async () => {
  const b = await webkit.launch()
  const packs = [],
    errors = [],
    snap = []
  fs.mkdirSync(dir, { recursive: true })
  try {
    const p = await b.newPage({ ...devices['iPhone 13'], viewport, screen: viewport, deviceScaleFactor: 3 })
    p.on('response', (r) => {
      const name = path.basename(new URL(r.url()).pathname)
      if (name.startsWith('car_') && name.endsWith('.pck')) packs.push([name, r.status()])
      if (r.status() >= 400) errors.push([name, r.status()])
    })
    p.on('pageerror', (e) => errors.push(e.message))
    p.on('console', (m) => {
      if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
        errors.push(m.text().slice(0, 180))
    })
    const shot = async (label) => {
      await p.screenshot({ path: path.join(dir, label + '.jpg'), quality: 98, scale: 'css' })
      await p.screenshot({
        path: path.join(dir, label + '-detail.png'),
        clip: { x: 26, y: 65, width: 489, height: 248 },
        scale: 'device',
      })
      snap.push([label, await p.evaluate(() => Math.round(performance.now()))])
    }
    await p.goto(base + '?lang=zh', { waitUntil: 'domcontentloaded' })
    await p.locator('[data-launch=mode]').tap({ timeout: 15000 })
    await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 45000 })
    await p.waitForTimeout(700)
    await p.touchscreen.tap(297, 123)
    await p.waitForTimeout(850)
    let tab = 0
    for (const name of only.length ? only : fleet) {
      const i = fleet.indexOf(name)
      assert(i >= 0)
      const next = Math.floor(i / classics.length)
      if (next !== tab) {
        await p.touchscreen.tap(622 + next * 141, 68)
        await p.waitForTimeout(400)
        tab = next
      }
      const slot = i % classics.length
      await p.touchscreen.tap(622 + (slot % 2) * 141, 116 + Math.floor(slot / 2) * 49)
      await p.waitForTimeout(1220)
      if (name !== 'gt')
        assert(packs.some(([file, status]) => file === 'car_' + name + '.pck' && status === 200), name)
      await shot(name)
      console.log(name, packs.length, errors.length)
    }
    assert.deepEqual(errors, [])
  } finally {
    fs.writeFileSync(path.join(dir, 'showroom.json'), JSON.stringify({ packs, snap, errors }, null, 2))
    await b.close()
  }
})().catch((e) => {
  console.error(String(e).slice(0, 350))
  process.exitCode = 1
})
