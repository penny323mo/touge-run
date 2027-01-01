// Production controls only. No canvas readback, no screen capture, no
// direct changes to the car. Diagnostic GL hooks are optional; compare
// first use and repeats separately in every fresh, local browser profile.
const { chromium, webkit, devices } = require('playwright')
const { cycleFrom } = require('./garage-catalog.cjs')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...cases] = process.argv.slice(2)
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))

function instrument(detail) {
  const events = [],
    frames = [],
    work = []
  let gl = null
  const old = HTMLCanvasElement.prototype.getContext
  HTMLCanvasElement.prototype.getContext = function (name, ...params) {
    const result = old.call(this, name, ...params)
    if (name === 'webgl2' && result) gl = result
    return result
  }
  const names = ['linkProgram', 'compileShader', 'texImage2D', 'texSubImage2D']
  if (detail)
    names.push(
      'getProgramParameter',
      'getProgramInfoLog',
      'getShaderParameter',
      'getUniformLocation',
      'getActiveUniform',
      'getAttribLocation',
      'getUniformBlockIndex',
      'bufferData',
      'bufferSubData',
      'useProgram',
      'drawElements',
      'drawArrays',
      'createTexture',
      'texStorage2D',
      'readPixels',
      'blitFramebuffer',
      'getBufferSubData',
      'finish',
      'generateMipmap',
    )
  for (const name of names) {
    const proto = WebGL2RenderingContext.prototype,
      fn = proto[name]
    if (!fn) continue
    proto[name] = function (...args) {
      const t = performance.now()
      const value = fn.apply(this, args)
      const duration = performance.now() - t
      if (
        duration >= 2 ||
        name === 'compileShader' ||
        name === 'linkProgram' ||
        name.startsWith('texImage') ||
        name.startsWith('texSubImage')
      )
        events.push([Math.round(t), name, Math.round(duration * 100) / 100])
      return value
    }
  }
  if (PerformanceObserver.supportedEntryTypes?.includes('longtask')) {
    new PerformanceObserver((list) => {
      for (const e of list.getEntries()) work.push([Math.round(e.startTime), Math.round(e.duration)])
    }).observe({ type: 'longtask' })
  }
  function tick() {
    frames.push(Math.round(performance.now() * 10) / 10)
    requestAnimationFrame(tick)
  }
  requestAnimationFrame(tick)
  window.garageTrace = () => {
    const ext = gl?.getExtension('WEBGL_debug_renderer_info')
    return {
      gpu: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'not reported',
      events,
      frames,
      work,
      end: performance.now(),
    }
  }
}
async function run(name) {
  const chromiumMode = name.includes('chromium'),
    regular = name.includes('menu'),
    firstOnly = name.endsWith('-first'),
    quick = name.split('-').includes('quick'),
    early = name.split('-').includes('early'),
    bundled = early || name.split('-').includes('gt'),
    detail = process.env.DETAIL === '1',
    large = name.includes('desktop')
  assert(!(regular && bundled))
  assert(!quick || (firstOnly && regular))
  assert(!early || (firstOnly && !regular))
  const b = await (chromiumMode ? chromium.launch({ channel: 'chromium' }) : webkit.launch())
  const viewport = large ? { width: 1280, height: 720 } : { width: 844, height: 390 }
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const report = {
    hash: manifest.build_sha256,
    built: manifest.built_utc,
    viewport,
    entry: regular ? 'menu' : bundled ? 'gt' : 'coupe',
    detail,
    firstOnly,
    quick,
    early,
    browser: b.version(),
    runs: [],
    errors: [],
    packs: [],
  }
  const scale = viewport.height / 720,
    w = viewport.width / scale
  const p = await b.newPage({
    ...(!large ? { ...devices['iPhone 13'], deviceScaleFactor: 3 } : {}),
    viewport,
    screen: viewport,
  })
  p.on('pageerror', (e) => report.errors.push(e.message))
  p.on('console', (e) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(e.text()))
      report.errors.push(e.text().slice(0, 150))
  })
  p.on('response', (r) => {
    if (r.url().endsWith('.pck')) report.packs.push([path.basename(r.url()), r.status()])
    if (r.status() >= 400) report.errors.push([new URL(r.url()).pathname, r.status()])
  })
  try {
    await p.addInitScript(instrument, detail)
    if (process.env.PROBE === '1') await p.addInitScript(require('./garage-draw.cjs'))
    if (detail) await p.addInitScript(require('./garage-programs.cjs'))
    const tap = async (x, y) =>
      large ? p.mouse.click(x, y) : p.touchscreen.tap(Math.round(x * scale), Math.round(y * scale))
    await p.goto(base + (regular || early ? '?lang=zh' : '?lang=zh&garage=' + report.entry), {
      waitUntil: 'domcontentloaded',
    })
    if (regular || early) await p.locator('[data-launch=mode]').click()
    await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 80000 })
    report.launch = await p.evaluate(() => Math.round(performance.now()))
    const check = async (id, x, y, ms = 775) => {
      const t = await p.evaluate(() => performance.now())
      await tap(x, y)
      // A cold compiler may still occupy the thread when a tap is delivered.
      // Observe its next paint before starting the dwell for a second action.
      await p.evaluate(
        () =>
          new Promise((resolve) =>
            requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(resolve))),
          ),
      )
      if (!quick || !['mode', 'select-coupe'].includes(id)) await p.waitForTimeout(ms)
      report.runs.push({ id, t })
    }
    if (early) {
      // Open the bundled GT before the indoor fleet passes are ready.
      await p.waitForTimeout(340)
      await check('mode', w / 2 - 199, 228, 0)
      await check('open', 110, 122, 1350)
    } else if (regular) {
      if (!quick) await p.waitForTimeout(900)
      await check('mode', w / 2 - 199, 228, 920)
      const width = Math.min(500, Math.max(400, w * 0.36))
      await check('select-coupe', w - 28 - width * 0.25, 215, 1550)
      await check('open', 110, 122, 1550)
    } else {
      await p.waitForFunction(() =>
        performance.getEntriesByType('resource').some((x) => x.name.endsWith('/car_coupe.pck')),
      )
      await p.waitForTimeout(1750)
    }
    await check('orbit', 563, 660)
    const cars = cycleFrom(bundled ? 'gt' : 'coupe')
    if (firstOnly) cars.splice(cars.indexOf('tofu') + 1)
    report.order = [...cars]
    const roomX = w - (bundled ? 268 : 457)
    for (let lap = 1; lap <= 2; lap++) {
      for (const car of cars) {
        await check(car + lap, w - 58, 360)
        if (early && car === 'coupe') {
          await check('outside', w - 457, 38, 890)
          await check('inside', w - 457, 38, 790)
        }
      }
      if (firstOnly) break
      await check('road' + lap, roomX, 38, 1150)
      await check('bay' + lap, roomX, 38, 900)
    }
    Object.assign(report, await p.evaluate(() => window.garageTrace()))
    if (process.env.PROBE === '1') {
      const [first] = await p.evaluate(() => window.firstStudio())
      assert(first, 'no full-size studio draw')
      const tap = report.runs.find((action) => action.id === 'open')
      const [submitted, width, height] = first
      const callback = report.frames.find((t) => t > submitted)
      assert(callback && (!tap || (submitted >= tap.t && callback < report.runs.find((r) => r.id === 'orbit').t)))
      report.room = { submitted, callback, width, height, tap: tap?.t }
    }
    if (detail) report.programs = await p.evaluate(() => window.garagePrograms())
    report.packsTiming = await p.evaluate(() =>
      performance
        .getEntriesByType('resource')
        .filter((x) => x.name.endsWith('.pck'))
        .map((x) => [x.name.split('/').pop(), Math.round(x.startTime), Math.round(x.responseEnd)]),
    )
    for (const [i, r] of report.runs.entries()) {
      const end = report.runs[i + 1]?.t || report.end
      const dt = report.frames.flatMap((time, j) =>
        j > 0 && time >= r.t && time < end ? [time - report.frames[j - 1]] : [],
      )
      const calls = report.events.filter((ev) => ev[0] >= r.t - 1 && ev[0] < end - 1)
      r.frames = dt.length
      r.maxMs = Number(Math.max(0, ...dt).toFixed(1))
      r.ms = Math.round(end - r.t)
      r.link = calls.filter((e) => e[1] === 'linkProgram').length
      r.uploads = calls.filter((e) => e[1].startsWith('tex')).length
      r.slowest = calls.toSorted((a, b) => b[2] - a[2]).slice(0, 2)
      r.task = report.work.filter((job) => job[0] >= r.t && job[0] < end)
    }
    fs.writeFileSync(path.join(dir, name + '.json'), JSON.stringify(report))
    console.log(
      name,
      report.gpu,
      'launch',
      report.launch,
      'ms',
      report.runs.map((r) => r.id + '=' + r.maxMs + '/' + r.link).join(' '),
    )
    for (const car of cars)
      if (car !== 'gt')
        assert(
          report.packs.some((q) => q[0] === 'car_' + car + '.pck' && q[1] === 200),
          car,
        )
    assert.deepEqual(report.errors, [])
    if (quick) await p.screenshot({ path: path.join(dir, name + '.png'), scale: 'css' })
  } finally {
    await b.close()
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  for (const name of cases) await run(name)
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
