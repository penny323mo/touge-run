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
      // Measure the pressed mark, not the translucent disc. At 844 × 390 with default
      // controls the gas circle uses a 108-unit radius in a 720-unit high viewport.
      // Its bright upper arc contracts from (108-3) to (108*.94-3) on press.
      const events = (window.events = [])
      for (const type of ['touchstart', 'touchend']) {
        addEventListener(type, (e) => {
          events.push({ type, trusted: e.isTrusted, at: performance.now(), samples: [] })
        }, { capture: true, passive: true })
      }
      const raf = window.requestAnimationFrame.bind(window)
      window.requestAnimationFrame = (fn) => raf((now) => {
        fn(now)
        const event = events.at(-1)
        if (!window.measure || !event || performance.now()-event.at>145 || event.done) return
        const canvas = document.querySelector('#canvas')
        const gl = canvas.getContext('webgl2')
        if (!gl || canvas.height!==1170 || canvas.width!==2532) throw Error('Unexpected viewport')
        const s = canvas.height/720
        const x = Math.round(canvas.width-(24+6+108)*s)
        const rest = Math.round((20+4+108+108-3)*s)
        const down = Math.round((20+4+108+108*.94-3)*s)
        const width=11, height=rest-down+5
        const pixels = new Uint8Array(width*height*4)
        const fbo = gl.getParameter(gl.READ_FRAMEBUFFER_BINDING)
        if (fbo) gl.bindFramebuffer(gl.READ_FRAMEBUFFER, null)
        gl.readPixels(x-5,down-2,width,height,gl.RGBA,gl.UNSIGNED_BYTE,pixels)
        if (fbo) gl.bindFramebuffer(gl.READ_FRAMEBUFFER, fbo)
        const elapsed = performance.now()-event.at
        const chroma = (row) => {
          let sum = 0
          for (let i=0;i<width*3;i++) {
            const n=(width*(row-down+1)+i)*4
            sum+=pixels[n+1]-(pixels[n]+pixels[n+2])/2
          }
          return Math.round(sum/(width*3)*10)/10
        }
        const high=chroma(rest), low=chroma(down)
        event.samples.push({ elapsed, high, low })
        const isDown = event.type==='touchstart'
        if (isDown ? low-high>=25 : high-low>=25) event.done=elapsed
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
    await p.evaluate(() => { window.measure = true })
    const controls = []
    const state = () => p.evaluate(() => window.__tougeRun.input)
    for (let i = 0; i < 10; i++) {
      await t('touchStart', gas)
      // The public telemetry bridge publishes every .25 s. Give it time
      // to update without using that delay in the rendered feedback metric.
      await p.waitForTimeout(370)
      controls.push(await state())
      if (!i) await shot('pressed')
      await t('touchEnd')
      await p.waitForTimeout(370)
      controls.push(await state())
    }
    const result = await p.evaluate(() => {
      window.measure=false
      const d=window.__tougeRun
      return {trace:window.events, game:d.build.built_utc, track:d.track, fade:d.touch.transparency}
    })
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
      ...result,
      controls,
      errors,
      browser: browser.version(),
    }
    fs.writeFileSync(path.join(dir, 'input.json'), JSON.stringify(output, null, 2))
    console.log(JSON.stringify(output).slice(0, 1000))
    assert.equal(result.track,'TRK-18')
    assert.equal(result.fade,75)
    assert.equal(result.trace.length,20)
    for (const [i,event] of result.trace.entries()) {
      assert(event.trusted && event.done>0 && event.done<155,'missing visual edge '+i)
      assert.equal(event.type,i%2?'touchend':'touchstart')
      if (i) assert(controls[i].frame_id > controls[i-1].frame_id,'no fresh telemetry at '+i)
      assert.equal(controls[i].throttle,i%2?0:1,'input edge '+i)
    }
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
