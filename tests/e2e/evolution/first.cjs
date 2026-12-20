const { webkit, devices } = require('playwright'),
  fs = require('fs'),
  path = require('path')
const [url, dir] = process.argv.slice(2),
  viewport = { width: 844, height: 390 }
if (!['localhost', '127.0.0.1'].includes(new URL(process.argv[2]).hostname)) throw Error('Local game only')
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser = await webkit.launch()
  const context = await browser.newContext({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
    recordVideo: { dir: path.join(process.env.TMPDIR, 'output'), size: viewport },
  })
  const p = await context.newPage(),
    video = p.video()
  const errors = [],
    shots = {},
    t0 = Date.now()
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 200))
  })
  async function capture(key) {
    const time = Date.now() - t0
    await p.screenshot({ path: dir + '/' + key + '.jpg', quality: 97, scale: 'css' })
    const info = await p.evaluate(() => {
      let s = window.__tougeRun
      return {
        ui: document.querySelector('#launch')?.innerText,
        build: s?.build,
        car: s?.car,
        track: s?.track,
        race: s?.race,
        paused: s?.paused,
        menu: s?.menu,
        controls: s?.controls,
        quality: s?.quality,
        telemetry: s?.telemetry,
        input: s?.input,
        coach: s?.coach,
        fx: s?.tyre_fx,
        keys: Object.keys(s || {}),
      }
    })
    shots[key] = { time, info }
    console.log(key, time, info.track, info.race?.phase, info.telemetry?.speed_kmh, info.paused)
  }
  try {
    await p.goto(url + '?lang=zh', { waitUntil: 'domcontentloaded', timeout: 60000 })
    await capture('home')
    await p.locator('[data-launch=quick]').tap({ timeout: 8000 })
    await p.waitForTimeout(1050)
    await capture('start')
    await p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 15000 },
    )
    await capture('go')
    await p.keyboard.down('ArrowUp')
    await p.waitForTimeout(2350)
    await capture('cruise')
    await p.keyboard.down('ArrowRight')
    await p.keyboard.down('Space')
    await p.waitForTimeout(380)
    await capture('drift')
    await p.keyboard.up('Space')
    await p.keyboard.up('ArrowRight')
    await p.waitForTimeout(1350)
    await capture('after')
    await p.keyboard.up('ArrowUp')
    await p.keyboard.press('p')
    await p.waitForTimeout(500)
    await capture('pause')
    await p.keyboard.press('p')
    await p.waitForTimeout(350)
    await p.keyboard.press('r')
    await p.waitForTimeout(550)
    await capture('recover')
  } catch (e) {
    console.log('probe:', e.message.slice(0, 165))
    await capture('interrupted')
    process.exitCode = 1
  } finally {
    console.log('errors', errors.length)
    fs.writeFileSync(dir + '/first.json', JSON.stringify({ shots, errors }, null, 2))
    await context.close()
    await video.saveAs(dir + '/first.webm')
    await video.delete()
    await browser.close()
    if (errors.length) process.exitCode = 1
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
