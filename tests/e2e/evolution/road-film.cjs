// Verify the real public media path, activation boundary and chapter switches.
// No account, recording, storage or changes to gameplay are needed.
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const { chromium, webkit, devices } = require('playwright')
const [url, out, ...requested] = process.argv.slice(2)
const base = new URL(url)
const local = base.protocol === 'http:' && base.hostname === '127.0.0.1'
assert(local || base.href === 'https://touge-run-five.vercel.app/')
const cars = ['muscle', 'coupe', 'sedan', 'hyper', 'pod', 'tofu', 'liner']
const cases = { phone: [390, 844], landscape: [844, 390], compact: [320, 568], desktop: [1280, 820] }
async function test(kind) {
  const [width, height] = cases[kind]
  const full = kind === 'desktop'
  const device = full ? {} : devices['iPhone 13']
  const b = await (full ? chromium.launch({ channel: 'chromium' }) : webkit.launch())
  const viewport = { width, height }
  const report = { browser: b.version(), viewport, requests: [], media: [], chapters: [], errors: [] }
  const file = (name) => path.join(out, kind + '-' + name)
  const p = await b.newPage({ ...device, viewport, screen: viewport, deviceScaleFactor: 1 })
  p.setDefaultTimeout(14000)
  const snap = (name) =>
    p.screenshot({ path: file(name + '.jpg'), fullPage: true, scale: 'css', quality: 96 })
  const media = (name) => name.endsWith('.mp4')
  let fault = false
  p.on('request', (r) => {
    const u = new URL(r.url())
    if (u.protocol.startsWith('http')) {
      assert.equal(u.origin, base.origin)
      report.requests.push(u.pathname)
    }
  })
  p.on('pageerror', (e) => report.errors.push(e.message))
  p.on('response', (r) => {
    const name = new URL(r.url()).pathname
    if (media(name)) report.media.push([name, r.status(), r.headers()['content-type']])
    if (r.status() >= 400 && !(fault && media(name))) report.errors.push([name, r.status()])
  })
  const picked = (car) => p.locator('.pick', { hasText: car.toUpperCase() })
  const check = async (car, angle = 'front') => {
    const problems = await p.evaluate(() => {
      const errors = []
      if (document.documentElement.scrollWidth > innerWidth) errors.push('overflow')
      for (const n of document.querySelectorAll('a,button,h1,.screen,.legend,video')) {
        const r = n.getBoundingClientRect()
        if (!r.width) continue
        if (r.left < -0.5 || r.right > innerWidth + 0.5 || n.scrollWidth > n.clientWidth + 1)
          errors.push(['layout', n.id || n.className, r.left, r.right, n.clientWidth, n.scrollWidth])
        if (n.matches('button,a') && r.height < 41) errors.push(['small target', n.id, r.height])
        if (n.matches('video') && Math.abs(r.height - (r.width * 784) / 844) > 1)
          errors.push(['aspect', r.width, r.height])
      }
      return errors
    })
    assert.deepEqual(problems, [])
    assert.equal(await picked(car).getAttribute('aria-pressed'), 'true')
    const chapter = String(cars.indexOf(car) + 1).padStart(2, '0')
    assert.equal((await p.locator('#count').textContent()).replace(/\s+/g, ' '), '片段 ' + chapter + ' / 07')
    assert.equal(await p.locator('#drive').evaluate((a) => a.href), new URL('?garage=' + car, base).href)
    assert.equal(
      await p.locator('#photo').evaluate((a) => a.href),
      new URL('compare.html#fleet-' + car + '-' + angle, base).href,
    )
  }
  const playing = async (i, angle = 'front') => {
    await p.waitForFunction(
      (n) => {
        const v = document.querySelector('video')
        return (
          v &&
          !v.paused &&
          !v.seeking &&
          v.readyState >= 2 &&
          v.currentTime >= 4.4 * n + 0.11 &&
          v.currentTime < 4.4 * (n + 1)
        )
      },
      i,
      { timeout: 22000 },
    )
    const probe = await p.locator('#clip').evaluate((v) => ({
      t: v.currentTime,
      seconds: v.duration,
      w: v.videoWidth,
      h: v.videoHeight,
      inline: v.playsInline,
      error: v.error?.code,
    }))
    assert(!probe.error && probe.inline)
    assert.equal(probe.w, 844)
    assert.equal(probe.h, 784)
    assert(Math.abs(probe.seconds - 4.4 * cars.length) < 0.03)
    await check(cars[i], angle)
    report.chapters.push({ ...probe, car: cars[i] })
  }
  try {
    await p.goto(new URL('compare.html#fleet-liner-front', base).href)
    await p.waitForFunction(() => document.getElementById('a')?.naturalWidth > 0)
    const ids = await p
      .locator('#choose option')
      .evaluateAll((xs) => Object.fromEntries(xs.map((opt) => [opt.value, opt.textContent.trim()])))
    // The gallery has its own running order. The label follows the garage slot instead.
    assert.deepEqual(ids, {
      'SPORT COUPE': '02　SPORT COUPE',
      'V8 MUSCLE': '03　V8 MUSCLE',
      'STREET SEDAN': '04　STREET SEDAN',
      'TOFU HATCH': '05　TOFU HATCH',
      'HYPER GT': '06　HYPER GT',
      'AERO POD': '07　AERO POD',
      STREAMLINER: '08　STREAMLINER',
    })
    report.garageLabels = ids
    const icons = async () =>
      p
        .locator('link[rel="icon"],link[rel="apple-touch-icon"]')
        .evaluateAll((xs) => xs.map((x) => [x.rel, x.href]))
    const siteIcons = await icons()
    assert.deepEqual(
      siteIcons.map((pair) => pair[0]),
      ['icon', 'apple-touch-icon'],
    )
    for (const [rel, href] of siteIcons) {
      const target = new URL(href)
      assert.equal(target.origin, base.origin)
      assert(target.pathname.endsWith('.' + rel + '.png'))
      const response = await fetch(href, { redirect: 'error' })
      assert.equal(response.status, 200)
      assert(response.headers.get('content-type').startsWith('image/png'))
      const bytes = Buffer.from(await response.arrayBuffer())
      assert.equal(bytes.subarray(1, 4).toString(), 'PNG')
      report[rel] = [target.pathname, bytes.readUInt32BE(16), bytes.readUInt32BE(20)]
    }
    const watch = p.locator('#watch')
    assert.equal(await watch.evaluate((a) => a.href), new URL('drive.html?view=front#liner', base).href)
    assert((await watch.boundingBox()).height >= 44)
    await snap('gallery')
    await watch.click()
    await p.waitForURL(new URL('drive.html?view=front#liner', base).href)
    assert.deepEqual(await icons(), siteIcons)
    await check('liner')
    for (const car of cars) {
      await picked(car).click()
      await check(car)
    }
    await p.waitForTimeout(500)
    assert.equal(await p.locator('#clip').getAttribute('src'), null)
    assert(!report.requests.some(media))
    await snap('ready')
    report.preloads = report.requests.filter(media).length
    await p.locator('#trigger').click()
    await playing(cars.length - 1)
    report.localCopy = await p.locator('#clip').evaluate((v) => v.currentSrc.startsWith('blob:'))
    if (report.media[0][1] === 206) assert(!report.localCopy, 'unneeded whole-file fallback')
    if (full && report.media[0][1] === 200) assert(report.localCopy, 'untested 200 response fallback')
    await snap('liner')
    await p.locator('#clip').evaluate((v) => v.pause())
    await p.waitForTimeout(180)
    assert(await p.locator('#clip').evaluate((v) => v.paused))
    for (let i = 0; i < cars.length - 1; i++) {
      await picked(cars[i]).click()
      await playing(i)
      if (['muscle', 'coupe', 'pod', 'tofu'].includes(cars[i])) await snap(cars[i])
    }
    await p.locator('#restart').click()
    await playing(0)
    if (full || kind === 'phone') {
      // Let the first transition occur naturally. The links must follow the picture.
      await playing(1)
      await picked('liner').click()
      await playing(cars.length - 1)
      await p.waitForFunction(() => document.querySelector('#clip').ended, null, { timeout: 9000 })
      await p.locator('#restart').click()
      await playing(0)
    }
    assert(report.media.some((item) => [200, 206].includes(item[1]) && item[2].startsWith('video/mp4')))
    assert.equal(new Set(report.media.map((r) => r[0])).size, 1)
    await p.locator('#photo').click()
    await p.waitForURL(new URL('compare.html#fleet-muscle-front', base).href)
    await p.locator('[data-type=scenes]').click()
    assert(await p.locator('#watch').isHidden())
    await p.locator('[data-type=fleet]').click()
    assert.equal(
      await p.locator('#watch').evaluate((a) => a.href),
      new URL('drive.html?view=side#muscle', base).href,
    )
    await p.goto(new URL('drive.html#not-a-car', base).href)
    await check('muscle', 'side')
    if (local && full) {
      fault = true
      await p.route('**/*.mp4', (r) => r.fulfill({ status: 503, body: 'unavailable' }))
      await p.locator('#trigger').click()
      await p.locator('#error').waitFor({ state: 'visible' })
      await snap('offline')
      await p.unroute('**/*.mp4')
      fault = false
      await p.locator('#trigger').click()
      await playing(0, 'side')
      assert(await p.locator('#error').isHidden())
      report.recovered = true
    }
    assert(!report.requests.some((r) => /\.(wasm|pck)$/.test(r)))
    assert.deepEqual(report.errors, [])
    report.pass = true
    console.log(
      kind,
      report.chapters.length,
      'chapter checks, preloads',
      report.preloads,
      'errors',
      report.errors.length,
    )
  } catch (e) {
    await snap('failure').catch(() => {})
    throw e
  } finally {
    fs.writeFileSync(path.join(out, kind + '.json'), JSON.stringify(report, null, 2) + '\n')
    await b.close()
  }
}
;(async () => {
  fs.mkdirSync(out, { recursive: true })
  for (const kind of requested.length ? requested : Object.keys(cases)) await test(kind)
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
