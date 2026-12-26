const { webkit, devices } = require('playwright'),
  fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...only] = process.argv.slice(2)
if (!['localhost', '127.0.0.1'].includes(new URL(process.argv[2]).hostname)) throw Error('Local game only')
const scenes = {
  // Matched rolling starts with the player stationary. Traffic moves from s=110.
  gridSaloon: ['01', 'dusk', 'clear', 107, 0, '', 'hood'],
  gridCompact: ['06', 'day', 'clear', 107, 0, '', 'hood'],
  gridLift: ['14', 'day', 'clear', 104, 0, '', 'hood'],
  gridNight: ['04', 'night', 'rain', 107, 0, '', 'hood'],
  forestBank: ['02','day','clear',502,71],
  forestBankAhead: ['02','day','clear',496,0,'','hood'],
  forestLongBank: ['02L','day','clear',1370,71],
  sakuraBank: ['08','day','clear',2166,71],
  cedarBank: ['13','day','clear',1199,71],
  backroad: ['01','dusk','clear',215],
  reverse: ['01','dusk','clear',1620],
  underSun: ['13','dusk','clear',643],
  lookBack: ['01','dusk','clear',253,154],
  boulevard: ['04','day','clear',90],
  straight: ['01', 'day', 'clear', 62],
  forest: ['02', 'day', 'clear', 160],
  approach: ['01', 'day', 'clear', 253],
  summit: ['01', 'dusk', 'clear', 90],
  coast: ['06', 'day', 'clear', 70, 48],
  snow: ['03', 'day', 'clear', 95],
  downtown: ['04', 'dusk', 'clear', 72],
  wet: ['04', 'night', 'rain', 65],
  showcase: ['04', 'night', 'rain', 65, 36],
  tunnel: ['13', 'night', 'rain', 643],
  dark: ['07', 'night', 'rain', 105],
  low: ['01', 'day', 'clear', 62, 0, 'low'],
  lowWet: ['04', 'night', 'rain', 65, 0, 'low'],
  hood: ['01', 'day', 'clear', 120, 0, '', 'hood'],
  coupe: ['06', 'dusk', 'clear', 65, 0, '', '', 'coupe'],
  hatch: ['02', 'day', 'clear', 220, 0, '', '', 'tofu'],
}
// Isolate the default bodies at the same marker, then inspect the rear
// quarter. These fixed-camera samples are separate from timing runs.
if (process.env.FLEET === '1') {
  for (const key of Object.keys(scenes)) delete scenes[key]
  for (const id of ['gt', 'coupe', 'muscle', 'sedan', 'tofu', 'hyper', 'pod', 'liner']) {
    scenes[id] = ['01', 'day', 'clear', 62, 0, '', '', id]
    scenes[id + '-side'] = ['01', 'day', 'clear', 62, 40, '', '', id]
    scenes[id + '-front'] = ['01', 'day', 'clear', 62, 139, '', '', id]
    scenes[id + '-profile'] = ['01', 'day', 'clear', 62, 90, '', '', id]
  }
}
const viewport = { width: 844, height: 390 }
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const m = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  const browser = await webkit.launch()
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
        errors.push(m.text().slice(0, 240))
    })
    for (const label of only.length ? only : Object.keys(scenes)) {
      const [id, time, weather, s, orbit = 0, quality = '', view = '', car = 'gt'] = scenes[label]
      const query = new URLSearchParams({
        track: 'TRK-' + id,
        time,
        weather,
        s,
        car,
        lang: 'zh',
        auto: 1,
        autohold: 45,
        ghost: 0,
      })
      const grid = label.startsWith('grid')
      if (grid) query.set('traffic', 1)
      if (label === 'gridLift' || label === 'reverse') query.set('dir','rev')
      if (orbit) query.set('orbit', orbit)
      if (quality) query.set('quality', quality)
      if (view) query.set('view', view)
      await p.goto(base + '?' + query, { waitUntil: 'domcontentloaded', timeout: 45000 })
      // The last easing step can move the recorded FOV by 0.001 degrees.
      const captureMinMs = grid ? 650 : process.env.SETTLED === '1' ? 5500 : 1750
      await p.waitForFunction(
        (minMs) => {
          let x = window.__tougeRun
          return (
            x?.race?.phase === 'RUNNING' &&
            x.race.time_ms >= minMs &&
            !x.paused &&
            !document.querySelector('#launch')
          )
        },
        captureMinMs,
        { timeout: 40000 },
      )
      const d = await p.evaluate(() => {
        const x = window.__tougeRun
        return {
          build: x.build.built_utc,
          car: x.car,
          track: x.track,
          ms: x.race.time_ms,
          progress: x.run.progress,
          kmh: x.telemetry.speed_kmh,
          pos: x.telemetry.pos,
          quality: x.quality,
          camera: x.camera,
          weather: x.weather,
          traffic: x.traffic,
          reverse: x.reverse,
          phase: x.race.phase,
          load: x.perf,
          coach: x.coach,
          controls: x.controls,
        }
      })
      d.captureMinMs = captureMinMs
      d.hash = m.build_sha256
      d.query = String(query)
      d.errors = errors
      assert.equal(d.build, m.built_utc)
      assert.equal(d.track, 'TRK-' + id)
      assert.equal(d.car, car)
      assert(d.ms < 45000 && d.kmh < 1)
      if (grid) {
        assert(d.traffic.on && d.traffic.cars > 0)
        assert.equal(d.reverse, label === 'gridLift')
        assert(d.ms <= 1150 && d.camera.hood)
      }
      if (label === 'tunnel') assert(d.weather.sheltered)
      await p.screenshot({ path: path.join(dir, label + '.jpg'), quality: 98, scale: 'css' })
      if (process.env.CLOSEUP === '1' && orbit && process.env.FLEET === '1') {
        await p.screenshot({
          path: path.join(dir, label + '-detail.png'),
          clip: { x: 215, y: 104, width: 414, height: 183 },
          scale: 'device',
        })
      }
      if (process.env.CLOSEUP === '1' && !orbit && view !== 'hood') {
        await p.screenshot({
          path: path.join(dir, label + '-car.png'),
          clip: { x: 293, y: 194, width: 258, height: 180 },
          scale: 'device',
        })
      }
      fs.writeFileSync(path.join(dir, label + '.json'), JSON.stringify(d, null, 2))
      console.log(label, d.kmh, d.progress, d.load.draw_calls, d.load.primitives, d.errors.length)
      assert.deepEqual(errors, [])
    }
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
