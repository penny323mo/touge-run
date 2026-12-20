// Read-only network check of the verified bundle. Use fresh ephemeral
// profiles, never a real device's storage or a signed-in account.
const { webkit, devices } = require('playwright')
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const [url, expectedManifest, folder] = process.argv.slice(2)
const base = new URL(url)
assert(
  (base.protocol === 'http:' && base.hostname === '127.0.0.1') ||
    base.href === 'https://touge-run-five.vercel.app/',
)
const expected = JSON.parse(fs.readFileSync(expectedManifest, 'utf8'))
assert(expected.game_sha256 && expected.build_sha256)
const viewport = { width: 844, height: 390 }
async function check() {
  fs.mkdirSync(folder, { recursive: true })
  const response = await fetch(new URL('BUILD_MANIFEST.json', base), { redirect: 'error' })
  assert.equal(response.status, 200)
  const served = await response.json()
  assert.deepEqual(served, expected)
  const result = {
    url: base.origin,
    build: served.build_sha256,
    game: served.game_sha256,
    time: served.built_utc,
    requests: [],
    errors: [],
    runs: [],
  }
  const browser = await webkit.launch()
  const save = () => fs.writeFileSync(path.join(folder, 'readback.json'), JSON.stringify(result, null, 2))
  try {
    result.webkit = browser.version()
    for (const mode of ['liner', 'quick']) {
      const ctx = await browser.newContext({
        ...devices['iPhone 13'],
        viewport,
        screen: viewport,
        deviceScaleFactor: 3,
      })
      const page = await ctx.newPage()
      page.on('pageerror', (err) => result.errors.push([mode, err.message.slice(0, 160)]))
      page.on('console', (msg) => {
        if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(msg.text()))
          result.errors.push([mode, msg.text().slice(0, 160)])
      })
      page.on('request', (req) => {
        if (!/^https?:/.test(req.url())) return
        const u = new URL(req.url())
        if (u.origin !== base.origin || req.method() !== 'GET')
          result.errors.push([mode, req.method(), u.origin])
        else result.requests.push([mode, u.pathname])
      })
      page.on('response', (res) => {
        if (res.status() >= 400) result.errors.push([mode, new URL(res.url()).pathname, res.status()])
      })
      const frame = (label) =>
        page.screenshot({ path: path.join(folder, mode + '-' + label + '.jpg'), quality: 98, scale: 'css' })
      const tap = async (x, y, ms = 680) => {
        await page.touchscreen.tap(x, y)
        await page.waitForTimeout(ms)
      }
      if (mode === 'liner') {
        await page.goto(new URL('compare.html#fleet-liner-side', base).href)
        await page.waitForFunction(() =>
          ['a', 'b'].every((id) => document.getElementById(id)?.naturalWidth > 0),
        )
        const button = page.locator('#drive')
        assert.equal(await button.evaluate((a) => a.href), new URL('?garage=liner', base).href)
        await frame('comparison')
        await button.tap()
        await page.waitForURL(/garage=liner/)
        await page.waitForFunction(
          () =>
            !document.querySelector('#launch') &&
            performance.getEntriesByType('resource').some((item) => item.name.endsWith('car_pod.pck')),
          null,
          { timeout: 90000 },
        )
        await page.waitForTimeout(850)
        await frame('showroom')
        await tap(156, 353, 860)
        await frame('side')
        await tap(596, 19, 860)
        await frame('outdoor')
        await tap(789, 19)
        await tap(365, 352)
        await tap(422, 355, 180)
      } else {
        await page.goto(new URL('?lang=zh', base).href, { waitUntil: 'domcontentloaded' })
        await page.locator('[data-launch=quick]').tap()
      }
      await page.waitForFunction(
        () =>
          window.__tougeRun?.race?.phase === 'RUNNING' &&
          !window.__tougeRun.paused &&
          !document.querySelector('#launch'),
        null,
        { timeout: 90000 },
      )
      await page.keyboard.down('ArrowUp')
      await page.waitForFunction(() => window.__tougeRun?.telemetry?.speed_kmh > 25, null, { timeout: 12000 })
      await frame('driving')
      const state = await page.evaluate(() => {
        const w = window.__tougeRun
        return {
          car: w.car,
          track: w.track,
          built: w.build.built_utc,
          speed: w.telemetry.speed_kmh,
          phase: w.race.phase,
        }
      })
      await page.keyboard.up('ArrowUp')
      assert.equal(state.built, served.built_utc)
      assert.equal(state.car, mode === 'quick' ? 'gt' : 'liner')
      assert.equal(state.track, 'TRK-01')
      assert.equal(state.phase, 'RUNNING')
      assert(state.speed > 25)
      result.runs.push(state)
      save()
      await ctx.close()
    }
    assert.deepEqual(result.errors, [])
    assert(!result.requests.some(([, p]) => /\/drive\.html$|\.mp4$/.test(p)), 'movie loaded without opt-in')
    const quick = result.requests.filter(([label]) => label === 'quick').map(([, p]) => p)
    assert(!quick.some((p) => /\/views\/|\/car_/.test(p)), 'quick loaded optional gallery resources')
    console.log('Verified release', served.build_sha256.slice(0, 12), JSON.stringify(result.runs))
  } finally {
    save()
    await browser.close()
  }
}
check().catch((e) => {
  console.error(e.stack?.slice(0, 500))
  process.exitCode = 1
})
