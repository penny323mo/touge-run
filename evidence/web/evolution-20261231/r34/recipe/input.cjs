const { chromium, devices } = require('playwright'),
  fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const { execFileSync } = require('node:child_process')
const [base, dir] = process.argv.slice(2)
if (!['localhost', '127.0.0.1'].includes(new URL(process.argv[2]).hostname)) throw Error('Local game only')
const viewport = { width: 844, height: 390 }
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser = await chromium.launch({
    channel: 'chromium',
    args: ['--autoplay-policy=no-user-gesture-required'],
  })
  try {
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
    const c = await p.context().newCDPSession(p),
      driver = await browser.newBrowserCDPSession()
    const snapshot = async () => {
      let ps = (await driver.send('SystemInfo.getProcessInfo')).processInfo.filter((r) =>
        ['renderer', 'GPU'].includes(r.type),
      )
      return ps.map((r) => ({
        type: r.type,
        secs: r.cpuTime,
        rssKiB: Number(
          execFileSync('/bin/ps', ['-p', String(r.id), '-o', 'rss='])
            .toString()
            .trim(),
        ),
      }))
    }
    await p.addInitScript(() => {
      window.feed = []
      window.trace = []
      window.press = 0
      window.addEventListener(
        'touchstart',
        () => {
          window.press = performance.now()
          window.trace.push(['start', press])
        },
        { capture: true, passive: true },
      )

      // Collect the first actual green fill in the pressed gas pad. Read a small patch of
      // the final canvas only on probe frames. These runs are never used for lap pacing.
      const raf = window.requestAnimationFrame.bind(window)
      window.requestAnimationFrame = (fn) =>
        raf((t) => {
          fn(t)
          if (!press || !window.__tougeRun || performance.now() - press > 450) return
          const canvas = document.querySelector('#canvas')
          const gl = canvas.getContext('webgl2')
          if (!gl) return
          const fbo = gl.getParameter(gl.READ_FRAMEBUFFER_BINDING)
          if (fbo) gl.bindFramebuffer(gl.READ_FRAMEBUFFER, null)
          const c = new Uint8Array(4)
          gl.readPixels(
            Math.round(0.951 * canvas.width),
            Math.round(0.208 * canvas.height),
            1,
            1,
            gl.RGBA,
            gl.UNSIGNED_BYTE,
            c,
          )
          if (fbo) gl.bindFramebuffer(gl.READ_FRAMEBUFFER, fbo)
          const elapsed = performance.now() - press
          window.trace.push([elapsed, ...c])
          if (c[1] > c[0] + 35 && c[1] > c[2] + 16 && c[1] > 70) {
            feed.push({ elapsed, color: [...c] })
            window.press = 0
          }
        })
    })
    await p.goto(base + '?lang=zh&track=TRK-18&car=gt&time=day&s=15&ghost=0', {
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
    const gpu = await p.evaluate(() => {
      const g = document.querySelector('#canvas').getContext('webgl2')
      const ext = g.getExtension('WEBGL_debug_renderer_info')
      return ext ? g.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'unknown'
    })
    const shot = async (name) =>
      p.screenshot({ path: path.join(dir, name + '.jpg'), quality: 96, scale: 'css' })
    const gas = { x: 768, y: 313, id: 1 },
      stick = { x: 90, y: 313, id: 2 },
      t = (type, ...touchPoints) => c.send('Input.dispatchTouchEvent', { type, touchPoints })
    const before = await snapshot(),
      t0 = Date.now()
    for (let i = 0; i < 10; i++) {
      await t('touchStart', gas)
      await p.waitForTimeout(155)
      if (!i) await shot('pressed')
      await t('touchEnd')
      await p.waitForTimeout(180)
    }
    const press = await p.evaluate(() => window.feed)
    const trace = await p.evaluate(() => window.trace)
    await t('touchStart', gas)
    await p.waitForTimeout(500)
    await t('touchStart', gas, stick)
    await t('touchMove', gas, { ...stick, x: 122 })
    await p.waitForTimeout(360)
    await shot('turn')
    const turning = await p.evaluate(() => window.__tougeRun.input)
    await t('touchEnd')
    await p.waitForTimeout(400)
    const released = await p.evaluate(() => window.__tougeRun.input)
    const after = await snapshot()
    const output = {
      gpu,
      before,
      after,
      elapsedMs: Date.now() - t0,
      turning,
      released,
      press,
      trace,
      errors,
      browser: browser.version(),
    }
    fs.writeFileSync(path.join(dir, 'input.json'), JSON.stringify(output, null, 2))
    console.log(JSON.stringify(output).slice(0, 1000))
    assert.equal(turning.throttle, 1)
    assert(turning.steer > 0)
    assert.equal(released.throttle, 0)
    assert.equal(released.steer, 0)
    assert.deepEqual(errors, [])
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
