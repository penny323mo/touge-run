const { webkit, devices } = require('playwright'),
  fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...only] = process.argv.slice(2)
if (!['localhost', '127.0.0.1'].includes(new URL(process.argv[2]).hostname)) throw Error('Local game only')
const viewport = { width: 844, height: 390 },
  cases = {
    mode: '',
    settings: '',
    series: '',
    duel: 'track=TRK-01&time=dusk&vs=2',
    traffic: 'track=TRK-02&traffic=1',
    attack: 'track=TRK-06&drift=1',
    rally: 'track=TRK-01&rally=1&seed=47829',
  }
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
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
        errors.push(m.text().slice(0, 200))
    })
    for (const label of only.length ? only : Object.keys(cases)) {
      const q = cases[label]
      await p.goto(base + '?lang=zh&' + q + (q ? '&car=gt&ghost=0&auto=1' : ''), {
        waitUntil: 'domcontentloaded',
        timeout: 60000,
      })
      const capture = async (name) => {
        await p.screenshot({ path: path.join(dir, name + '.jpg'), quality: 97, scale: 'css' })
      }
      if (!q) {
        await p.locator('[data-launch=' + label + ']').tap({ timeout: 15000 })
        await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 40000 })
        await p.waitForTimeout(850)
        await capture(label)
      } else {
        await p.waitForFunction(
          () =>
            window.__tougeRun?.race?.phase === 'RUNNING' &&
            !window.__tougeRun.paused &&
            !document.querySelector('#launch'),
          null,
          { timeout: 40000 },
        )
        const shots = []
        for (const ms of label === 'traffic'
          ? [3800, 8400, 13800]
          : label === 'attack'
            ? [3500, 9600]
            : [2600, 5800, 10500]) {
          await p.waitForFunction((x) => window.__tougeRun.race.time_ms >= x, ms, { timeout: 22000 })
          const data = await p.evaluate(() => {
            const r = window.__tougeRun
            return {
              build: r.build.built_utc,
              track: r.track,
              progress: r.run.progress,
              kmh: r.telemetry.speed_kmh,
              ms: r.race.time_ms,
              vs: r.versus,
              traffic: r.traffic,
              drift: r.drift,
              drift_run: r.drift_run,
              rally: r.rally,
              coach: r.coach,
              weather: r.weather,
            }
          })
          await capture(label + '-' + ms)
          shots.push(data)
        }
        fs.writeFileSync(path.join(dir, label + '.json'), JSON.stringify({ shots, errors }, null, 2))
      }
      console.log(label, errors.length)
      assert.deepEqual(errors, [])
    }
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
