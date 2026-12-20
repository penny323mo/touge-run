// Exercise deep links in the real WebKit export. Local-only and no OS sharing.
// The sender/recipient CDP test in run-player.cjs separately drives two full laps.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir, ...only] = process.argv.slice(2)
const host = new URL(base).origin
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
const cases = {
  reverse: 'track=TRK-04&dir=rev&car=coupe&time=night&weather=rain&beat=92999&gates=27000.56000.92999',
  simple: 'track=TRK-01&car=gt&beat=84150',
  penalty: 'track=TRK-01&car=gt&beat=92000&gates=27000.56000.90000',
  malformed: 'track=TRK-01&car=gt&beat=93000&gates=27000.56000',
  bad: 'track=TRK-01&car=gt&beat=8%3A00',
  start: 'track=TRK-01&car=gt&beat=92000&s=300',
  auto: 'track=TRK-01&car=gt&beat=92000&auto=1',
  duel: 'track=TRK-01&car=gt&beat=92000&vs=1',
  weather: 'track=TRK-01&car=gt&beat=92000&weather=unknown',
  seriesEn: null,
  seriesZh: null,
}
async function run(browser, name) {
  const viewport = { width: 667, height: 375 }
  const p = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 2,
  })
  const errors = [],
    remote = [],
    snap = {}
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('request', (r) => {
    const u = new URL(r.url())
    if (/^https?:$/.test(u.protocol) && u.origin !== host) remote.push(u.origin)
  })
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 150))
  })
  const photo = async (suffix) =>
    p.screenshot({ path: path.join(dir, name + suffix + '.jpg'), quality: 97, scale: 'css' })
  try {
    await p.goto(
      base + '?lang=' + (name === 'seriesZh' || name === 'simple' ? 'zh' : 'en') + '&' + (cases[name] || ''),
      { waitUntil: 'domcontentloaded' },
    )
    if (cases[name] === null) {
      await p.locator('[data-launch=series]').tap({ timeout: 15000 })
      await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 45000 })
      await p.waitForTimeout(900)
      await photo('')
      snap.menu = await p.evaluate(() => window.__tougeRun?.menu)
    } else {
      await p.waitForFunction(
        () => window.__tougeRun?.race?.phase === 'RUNNING' && !document.querySelector('#launch'),
        null,
        { timeout: 45000 },
      )
      await p.waitForTimeout(700)
      const s = await p.evaluate(() => window.__tougeRun)
      Object.assign(snap, {
        build: s.build.built_utc,
        track: s.track,
        reverse: s.reverse,
        car: s.car,
        rain: s.weather.rain,
        race: s.race,
        controls: s.controls,
      })
      await photo('')
      if (name === 'reverse') {
        assert.equal(s.car, 'coupe')
        assert.equal(s.track, 'TRK-04')
        assert(s.reverse && s.weather.rain)
        assert.equal(s.race.challenge.target, 92999)
        assert.deepEqual(s.race.challenge.sectors, [27000, 29000, 36999])
      } else if (name === 'simple') {
        assert.equal(s.race.challenge.target, 84150)
        assert.deepEqual(s.race.challenge.sectors, [])
      } else if (name === 'penalty') {
        assert.equal(s.race.challenge.target, 92000)
        assert.deepEqual(s.race.challenge.sectors, [27000, 29000, 34000])
      } else assert(!s.race.challenge)
      assert.equal(s.best_ms, 0)
      if (name === 'reverse') {
        // Shell-only compatibility check. Including splits forces the dialog
        // even in browsers with native sharing. No contact or clipboard access.
        await p.evaluate(() =>
          window.__tougeShareDaily(
            '2026-12-19',
            'daily',
            'Challenge',
            'Copy',
            'Close',
            2590,
            '14000.31000',
            'Include checkpoint times',
          ),
        )
        const d = p.locator('#touge-share-dialog'),
          field = d.locator('input[readonly]')
        const url = new URL(await field.inputValue())
        assert.equal(url.origin, host)
        assert.equal(url.search, '?daily=2026-12-19&target=2590')
        const box = d.locator('input[type=checkbox]')
        await box.check()
        assert.equal(new URL(await field.inputValue()).searchParams.get('splits'), '14000.31000')
        await box.uncheck()
        assert.equal(await field.inputValue(), url.href)
        await d.locator('button').last().tap()
        await d.waitFor({ state: 'hidden' })
        snap.daily = 'ok'
      }
    }
    assert.deepEqual(errors, [])
    assert.deepEqual(remote, [])
    console.log(name, 'ok', snap.race?.challenge?.target || 0)
  } catch (e) {
    await photo('-problem').catch(() => {})
    throw e
  } finally {
    fs.writeFileSync(
      path.join(dir, name + '.json'),
      JSON.stringify({ name, query: cases[name], ...snap, remote, errors }, null, 2),
    )
    await p.close()
  }
}
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const b = await webkit.launch()
  try {
    for (const key of only.length ? only : Object.keys(cases)) await run(b, key)
  } finally {
    await b.close()
  }
})().catch((e) => {
  console.error(e.stack?.slice(0, 450))
  process.exitCode = 1
})
