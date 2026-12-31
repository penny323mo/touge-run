// Open real gallery routes. Export the car at the same size, yaw and elevation
// each time. Follow the in-game controls into a race to verify the selection.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...requested] = process.argv.slice(2)
const { fleet: ids } = require('./garage-catalog.cjs')
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
// Read back the browser's lossless screenshot, never the game's internal
// preference. This catches the case where the switch changes but the mesh
// stays visible, or where the next boot silently drops an IndexedDB write.
async function difference(page, first, second, rect) {
  return page.evaluate(
    async ({ images, rect }) => {
      const [x, y, width, height] = rect
      const canvas = document.createElement('canvas')
      canvas.width = width
      canvas.height = height
      const ctx = canvas.getContext('2d', { willReadFrequently: true })
      const pixels = []
      for (const src of images) {
        const img = new Image()
        img.src = src
        await img.decode()
        ctx.drawImage(img, x, y, width, height, 0, 0, width, height)
        pixels.push(ctx.getImageData(0, 0, width, height).data)
      }
      let n = 0
      for (let i = 0; i < pixels[0].length; i += 4) {
        let d = 0
        for (let c = 0; c < 3; c++) d += Math.abs(pixels[0][i + c] - pixels[1][i + c])
        if (d > 72) n++
      }
      return n
    },
    { images: [first, second].map((b) => 'data:image/png;base64,' + b.toString('base64')), rect },
  )
}
async function main() {
  const browser = await webkit.launch()
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const audit = { hash: manifest.build_sha256, built: manifest.built_utc, checks: [], errors: [] }
  fs.mkdirSync(dir, { recursive: true })
  try {
    for (const id of requested.length ? requested : [...ids, 'malformed', 'race', 'daily']) {
      const viewport = { width: 844, height: 390 }
      const c = await browser.newContext({
        ...devices['iPhone 13'],
        viewport,
        screen: viewport,
        deviceScaleFactor: 3,
      })
      const p = await c.newPage()
      const seen = [],
        errors = audit.errors
      p.on('pageerror', (e) => errors.push([id, e.message]))
      p.on('request', (req) => {
        const u = new URL(req.url())
        if (u.pathname.endsWith('.pck') || u.pathname.includes('/views/') || u.pathname.includes('bad_car'))
          seen.push(u.pathname)
      })
      p.on('response', (r) => {
        if (r.status() >= 400) errors.push([id, r.status(), new URL(r.url()).pathname])
      })
      p.on('console', (m) => {
        if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
          errors.push([id, m.text().slice(0, 200)])
      })
      const shot = async (label) =>
        p.screenshot({ path: path.join(dir, id + '-' + label + '.jpg'), quality: 98, scale: 'css' })
      const sample = async (label) =>
        p.screenshot({ path: path.join(dir, id + '-' + label + '.png'), scale: 'css' })
      const tap = async (x, y, ms = 600) => {
        await p.touchscreen.tap(x, y)
        await p.waitForTimeout(ms)
      }
      const output = { id, seen }
      audit.checks.push(output)
      try {
        const gallery = id === 'muscle' && process.env.VIEW_ONLY !== '1'
        const driftProbe = id === 'drift-moto' || id === 'drift-roadster'
        if (gallery) {
          await p.goto(new URL('compare.html#fleet-muscle-side', base).href)
          await p.waitForFunction(() => document.getElementById('b').naturalWidth > 0)
          const button = p.locator('#drive')
          assert.equal(new URL(await button.evaluate((a) => a.href)).search, '?garage=muscle')
          await button.tap()
          await p.waitForURL(/garage=muscle/)
        } else {
          const q =
            id === 'malformed'
              ? 'garage=..%2Fbad_car'
              : id === 'race'
                ? 'garage=muscle&track=TRK-01&car=coupe'
                : id === 'daily'
                  ? 'garage=muscle&daily=1'
                  : driftProbe
                    ? 'track=TRK-02&drift=1&car=' + id.slice(6)
                    : 'garage=' + id
          await p.goto(base + '?' + q, { waitUntil: 'domcontentloaded', timeout: 60000 })
        }
        await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 60000 })
        const race = async () => {
          await p.waitForFunction(
            () => window.__tougeRun?.race?.phase === 'RUNNING' && !window.__tougeRun.paused,
            null,
            { timeout: 45000 },
          )
          const x = await p.evaluate(() => ({
            car: window.__tougeRun.car,
            track: window.__tougeRun.track,
            version: window.__tougeRun.build.built_utc,
            drift: window.__tougeRun.drift_run.on,
          }))
          assert.equal(x.version, manifest.built_utc)
          output.race = x
          if (driftProbe) {
            assert.equal(x.car, id.slice(6))
            assert.equal(x.drift, id === 'drift-roadster')
          } else if (id !== 'daily') assert.equal(x.car, id === 'race' ? 'coupe' : id)
          await shot('race')
        }
        if (id === 'race' || id === 'daily' || driftProbe) {
          await race()
          continue
        }
        if (ids.includes(id) && id !== 'gt')
          await p.waitForFunction(
            (id) =>
              performance.getEntriesByType('resource').some((e) => e.name.endsWith('/car_' + id + '.pck')),
            id,
            { timeout: 18000 },
          )
        await p.waitForTimeout(1550)
        await shot('open')
        assert(!seen.some((s) => s.includes('bad_car')))
        if (!gallery) assert(!seen.some((s) => s.includes('/views/')))
        if (id === 'malformed') {
          assert(!seen.some((v) => v.includes('/car_')))
          assert(!(await p.evaluate(() => window.__tougeRun?.race?.phase === 'RUNNING')))
          continue
        }
        assert(!(await p.evaluate(() => window.__tougeRun?.race?.phase === 'RUNNING')))
        if (id !== 'gt') assert(seen.some((s) => s.endsWith('/car_' + id + '.pck')))
        if (process.env.VIEW_ONLY !== '1' || process.env.SWITCHES === '1') {
          const fixed = id === 'gt' || id === 'moto'
          const roomX = fixed ? 689 : 596
          const studio = await sample('bay')
          await tap(roomX, 19, 650)
          const road = await sample('road')
          await tap(roomX, 19, 610)
          const back = await sample('back')
          const rect = [75, 61, 670, 270]
          output.pixels = {
            road: await difference(p, studio, road, rect),
            restore: await difference(p, studio, back, rect),
          }
          assert(output.pixels.road > 26000, 'road and studio should be distinct')
          assert(output.pixels.restore < 1500, 'projection changed after restoring the bay')
          if (id === 'tofu') {
            // The control on the classic operates the pair itself. Confirm
            // the pixels at the nose, independently of the button's label.
            const nose = [515, 145, 158, 117]
            await tap(689, 20, 700)
            const folded = await sample('lowered')
            output.pixels.retract = await difference(p, studio, folded, nose)
            assert(output.pixels.retract > 220, 'headlights stayed raised')
            await tap(roomX, 19, 600)
            await tap(roomX, 19, 610)
            const toggled = await sample('lowered-room')
            assert((await difference(p, folded, toggled, nose)) < 80, 'room change reset the lights')
            await tap(689, 20, 120)
            await tap(689, 20, 630)
            const reversed = await sample('reversed')
            assert((await difference(p, folded, reversed, nose)) < 80, 'interrupted lowering did not settle')
            await tap(689, 20, 650)
            const up = await sample('raised')
            output.pixels.raised = await difference(p, studio, up, nose)
            assert(output.pixels.raised < 80, 'headlights did not return to their original position')
          } else if (!fixed) {
            // Open-wheel vehicles carry markings on wings and sidepods.
            const door = ['kart', 'formula', 'grandprix'].includes(id) ? rect : [255, 165, 260, 104]
            await tap(689, 20, 670)
            const plain = await sample('plain')
            output.pixels.livery = await difference(p, studio, plain, door)
            assert(output.pixels.livery > 300, 'livery pixels missing on the door')
            if (id === 'coupe') {
              await tap(673, 355, 1150)
              const red = await sample('red-plain')
              output.pixels.paint = await difference(p, plain, red, door)
              assert(output.pixels.paint > 4000, 'paint did not change')
              await p.reload({ waitUntil: 'domcontentloaded' })
              await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 45000 })
              await p.waitForTimeout(1800)
              const after = await sample('saved')
              output.pixels.reload = await difference(p, red, after, rect)
              assert(output.pixels.reload < 480, 'paint or livery lost on reload')
              await tap(627, 353, 540)
            }
            await tap(689, 20, 610)
            const restored = await sample('film-restored')
            output.pixels.reapply = await difference(p, studio, restored, door)
            assert(output.pixels.reapply < 160, 'restored racing film does not match')
          }
        }
        if (process.env.QUICK !== '1') {
          await tap(156, 353, 760)
          await shot('side')
          await tap(54, 353, 790)
          await shot('front')
          if (id === 'tofu') {
            await tap(689, 20, 640)
            await shot('folded')
            await tap(726, 349, 600)
            await shot('folded-paint')
            await tap(627, 353, 630)
            await tap(689, 20, 640)
            await shot('raised-front')
          }
          await tap(255, 353, 790)
          await shot('rear')
          await tap(726, 349, 520)
          await shot('alternate')
        }
        if (process.env.VIEW_ONLY !== '1') {
          await tap(789, 19, 550)
          await shot('selected')
          await tap(365, 352, 650)
          await shot('course')
          await tap(422, 355, 210)
          await race()
        }
      } finally {
        console.log(
          id,
          seen
            .filter((v) => v.includes('/car_'))
            .map((x) => path.basename(x))
            .join(' '),
          output.race?.car || '',
          errors.length,
        )
        await c.close()
        fs.writeFileSync(path.join(dir, 'results.json'), JSON.stringify(audit, null, 2))
      }
    }
    assert.deepEqual(audit.errors, [])
  } finally {
    await browser.close()
  }
}
main().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
