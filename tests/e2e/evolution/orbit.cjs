// Use only real menu, touch and mouse actions. Never set the car or yaw in engine data.
const { webkit, chromium, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...requested] = process.argv.slice(2)
assert(['localhost', '127.0.0.1'].includes(new URL(base).hostname))
const sizes = {
  phone: [844, 390],
  touch: [844, 390],
  compact: [667, 375],
  wide: [932, 430],
  tablet: [951, 668],
  portrait: [390, 844],
  portraitZh: [390, 844],
  upright: [668, 902],
  desktop: [1280, 720],
}
function clamp(x, a, b) {
  return Math.min(Math.max(x, a), b)
}
async function inspect(key) {
  const [width, height] = sizes[key],
    viewport = { width, height }
  const touch = key === 'touch',
    mouse = key === 'desktop',
    replay = touch || key === 'phone'
  const browser = touch ? await chromium.launch({ channel: 'chromium' }) : await webkit.launch()
  const info = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const out = path.join(dir, key)
  fs.mkdirSync(out, { recursive: true })
  const errors = [],
    taps = [],
    packs = [],
    captures = []
  const ctx = await browser.newContext({
    ...(mouse ? {} : { ...devices['iPhone 13'], deviceScaleFactor: height > 600 ? 2 : 3 }),
    viewport,
    screen: viewport,
    ...(replay ? { recordVideo: { dir: out, size: viewport } } : {}),
  })
  const p = await ctx.newPage()
  const t0 = Date.now()
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('response', (r) => {
    if (r.url().endsWith('.pck')) packs.push([path.basename(r.url()), r.status()])
    if (r.status() >= 400) errors.push([path.basename(r.url()), r.status()])
  })
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 200))
  })
  const scale = Math.min(width / clamp(Math.round((720 * width) / height), 860, 1280), height / 720)
  const w = width / scale,
    h = height / scale
  const tap = async (x, y, ms = 350) => {
    const a = Math.round(x * scale),
      b = Math.round(y * scale)
    taps.push([Date.now() - t0, a, b])
    if (mouse) await p.mouse.click(a, b)
    else await p.touchscreen.tap(a, b)
    await p.waitForTimeout(ms)
  }
  const shot = async (label) => {
    captures.push([Date.now() - t0, label])
    await p.screenshot({ path: path.join(out, label + '.jpg'), scale: 'css', quality: 97 })
    if (label === 'open' || label === 'side' || label === 'drag')
      await p.screenshot({
        path: path.join(out, label + '-detail.png'),
        scale: 'device',
        clip: {
          x: Math.round(width * 0.075),
          y: Math.round(height * 0.16),
          width: Math.round(width * 0.85),
          height: Math.round(height * 0.65),
        },
      })
  }
  const drag = async () => {
    if (touch) {
      const c = await ctx.newCDPSession(p)
      const finger = (i) => ({
        id: 1,
        x: Math.round(width * (0.31 + (0.32 * i) / 18)),
        y: Math.round(height * (0.64 - (0.27 * i) / 18)),
      })
      const send = (type, ...touchPoints) => c.send('Input.dispatchTouchEvent', { type, touchPoints })
      await send('touchStart', finger(0))
      for (let i = 1; i <= 18; i++) {
        await send('touchMove', finger(i))
        await p.waitForTimeout(28)
      }
      await send('touchEnd')
    } else {
      await p.mouse.move(0.31 * width, 0.64 * height)
      await p.mouse.down()
      await p.mouse.move(0.63 * width, 0.37 * height, { steps: 24 })
      await p.mouse.up()
    }
    await p.waitForTimeout(500)
  }
  const stacked = h >= w * 1.6
  const paintStart = w - 18 - Math.min(420, w - 506)
  const actions = stacked ? (w - 46) / 4 : Math.min(154, (paintStart - 34) / 4)
  const view = async (i) => tap(28 + actions * (0.5 + i) - 5, h - 60, 740)
  try {
    await p.goto(
      base +
        '?lang=' +
        (key === 'phone' || key === 'touch' || key === 'upright' || key === 'portraitZh' ? 'zh' : 'en'),
      { waitUntil: 'domcontentloaded', timeout: 60000 },
    )
    const el = p.locator('[data-launch=mode]')
    if (mouse) await el.click({ timeout: 20000 })
    else await el.tap({ timeout: 20000 })
    await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 60000 })
    await p.waitForTimeout(900)
    await tap(w / 2 - 199, h / 2 - 132, 910)
    const tall = w < h && h >= 1000
    const panel = tall ? w - 56 : clamp(w * 0.36, 400, 500)
    const top = tall ? 118 + clamp(h - 118 - 352 - 230 - 130, 200, 620) : 118
    const pick = async (i) =>
      tap(
        (tall ? 28 : w - panel - 28) + panel * (i % 2 ? 0.75 : 0.25),
        top + Math.floor(i / 2) * 88 + 37,
        1350,
      )
    await pick(1)
    await shot('garage')
    await tap(110, 122, 610)
    await shot('open')
    await view(1)
    await shot('side')
    if (touch || mouse) {
      await drag()
      await shot('drag')
      await p.waitForTimeout(360)
      await shot('hold')
    }
    await view(2)
    await shot('rear')
    await tap(w - 58, h / 2, 960)
    await shot('next-car')
    const cell = stacked ? (w - 46) / 5 : Math.min(84, (w - 506) / 5)
    if (stacked) assert(92 * scale >= 40, 'portrait switch targets too short')
    await tap(w - 18 - cell * 3.55, h - (stacked ? 193 : 60), 530)
    await shot('paint')
    if (stacked) {
      await p.setViewportSize({ width: height, height: width })
      await p.waitForTimeout(730)
      await shot('turned')
      await p.setViewportSize(viewport)
      await p.waitForTimeout(730)
      await shot('upright-again')
    }
    await view(0)
    await shot('front')
    await view(3)
    await p.waitForTimeout(1380)
    await shot('orbit')
    await tap(w - 100, 38, 430)
    await shot('return')
    if (touch || mouse) {
      const available = tall ? w : w - panel - 28
      await tap(available * 0.5 + 110, h - 66, 650)
      await shot('course')
      await tap(w / 2, h - 70, 250)
      await p.waitForFunction(
        () => window.__tougeRun?.race?.phase === 'RUNNING' && !window.__tougeRun.paused,
        null,
        { timeout: 45000 },
      )
      const car = await p.evaluate(() => window.__tougeRun.car)
      assert.equal(car, 'muscle')
      await shot('driving')
    }
    assert.deepEqual(errors, [])
    console.log(key, 'rendered', captures.length, 'captures')
  } catch (e) {
    console.error(key, e.message.slice(0, 250), errors.slice(0, 2))
    process.exitCode = 1
    await shot('error').catch(() => {})
  } finally {
    const vid = p.video()
    await ctx.close()
    if (vid) fs.renameSync(await vid.path(), path.join(out, 'orbit.webm'))
    await browser.close()
    fs.writeFileSync(
      path.join(out, 'run.json'),
      JSON.stringify({ build: info.build_sha256, viewport, scale, taps, packs, captures, errors }, null, 2),
    )
  }
}
;(async () => {
  for (const name of requested.length ? requested : Object.keys(sizes)) await inspect(name)
})().catch((e) => {
  console.error(String(e).slice(0, 320))
  process.exitCode = 1
})
