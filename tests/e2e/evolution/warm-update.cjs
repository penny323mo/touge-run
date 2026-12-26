// Keep one ephemeral WebKit tab and its cache alive across a release.
// This is a reader. The operator changes the served build independently.
const assert = require('node:assert/strict')
const crypto = require('node:crypto')
const fs = require('node:fs')
const path = require('node:path')
const readline = require('node:readline/promises')
const { devices, webkit } = require('playwright')
const [origin, before, after, dest, variant = 'muscle'] = process.argv.slice(2)
assert(['muscle', 'traffic'].includes(variant))
const traffic = variant === 'traffic'
const root = new URL(origin)
assert(root.href === 'https://touge-run-five.vercel.app/' || /^http:\/\/127\.0\.0\.1:\d+\/$/.test(root.href))
const get = (file) => JSON.parse(fs.readFileSync(file, 'utf8'))
const previous = get(before)
const next = get(after)
const carFile = (version) => version.files.find((file) => file.path.endsWith('/car_muscle.pck'))
assert.notEqual(previous.built_utc, next.built_utc)
const streetFile = version => version.files.find(file => file.path.endsWith('/traffic.pck'))
const changed = traffic ? streetFile : carFile
assert.notEqual(changed(previous).sha256, changed(next).sha256)
assert.notEqual(carFile(previous).path, carFile(next).path)
const output = (file) => path.join(dest, file)
const viewport = { width: 844, height: 390 }
const route = new URL('?lang=zh&track=TRK-01&car=muscle&time=day&weather=clear&ghost=0', root).href
const street = new URL('?lang=zh&track=TRK-01&car=gt&time=dusk&traffic=1&ghost=0', root).href
const audit = { url: route, viewport, errors: [], requests: [], readings: [] }
async function verifySite(expected) {
  const res = await fetch(new URL('BUILD_MANIFEST.json', root), { redirect: 'error' })
  assert.equal(res.status, 200)
  assert.deepEqual(await res.json(), expected)
}
async function test() {
  fs.mkdirSync(dest, { recursive: true })
  assert(!fs.existsSync(output('update.json')))
  const save = () => fs.writeFileSync(output('update.json'), JSON.stringify(audit, null, 2) + '\n')
  await verifySite(previous)
  const browser = await webkit.launch()
  audit.webkit = browser.version()
  const page = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
  })
  const snap = (name) => page.screenshot({ path: output(name + '.jpg'), scale: 'css', quality: 97 })
  const tap = async (x, y) => {
    await page.touchscreen.tap(x, y)
    await page.waitForTimeout(350)
  }
  let stage = 'before'
  page.on('pageerror', (e) => audit.errors.push([stage, e.message.slice(0, 150)]))
  page.on('console', (msg) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(msg.text()))
      audit.errors.push([stage, msg.text().slice(0, 150)])
  })
  page.on('request', (req) => {
    if (!/^https?:/.test(req.url())) return
    const u = new URL(req.url())
    audit.requests.push([stage, req.method(), u.pathname])
    if (u.origin !== root.origin || req.method() !== 'GET' || u.pathname.startsWith('/views/'))
      audit.errors.push([stage, 'unexpected resource', u.pathname])
  })
  page.on('response', (res) => {
    if (res.status() >= 400) audit.errors.push([stage, new URL(res.url()).pathname, res.status()])
  })
  const navigate = { waitUntil: 'domcontentloaded', timeout: 90000 }
  async function readRace(expected) {
    const pack = carFile(expected)
    const response = page.waitForResponse((r) => new URL(r.url()).pathname.endsWith('/car_muscle.pck'), {
      timeout: 100000,
    })
    const [res] = await Promise.all([
      response,
      stage === 'before' ? page.goto(route, navigate) : page.reload(navigate),
    ])
    const bytes = await res.body()
    const sha = crypto.createHash('sha256').update(bytes).digest('hex')
    assert.equal(res.status(), 200)
    assert.equal(new URL(res.url()).pathname, '/' + pack.path)
    assert.equal(sha, pack.sha256)
    assert.equal(bytes.length, pack.bytes)
    await page.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !document.querySelector('#launch') &&
        !window.__tougeRun.paused &&
        window.__tougeRun.race.time_ms >= 2000,
      null,
      { timeout: 90000 },
    )
    const state = await page.evaluate(() => {
      const g = window.__tougeRun
      return {
        version: g.build.built_utc,
        car: g.car,
        track: g.track,
        ms: g.race.time_ms,
        phase: g.race.phase,
        steer: g.controls.steer_level,
        brake: g.controls.brake_level,
        line: g.coach.line,
        nav: performance.getEntriesByType('navigation')[0]?.type,
      }
    })
    audit.readings.push({
      stage,
      build: expected.build_sha256,
      file: pack.path,
      sha,
      bytes: bytes.length,
      state,
    })
    await snap(stage + '-road')
    save()
    assert.equal(page.url(), route)
    assert.equal(state.version, expected.built_utc)
    assert.equal(state.nav, stage === 'before' ? 'navigate' : 'reload')
    assert.equal(state.track, 'TRK-01')
    assert.equal(state.car, 'muscle')
    assert.equal(state.phase, 'RUNNING')
    assert.deepEqual([state.steer, state.brake, state.line], [4, 1, false])
    assert.deepEqual(audit.errors, [])
    console.log(
      stage,
      expected.build_sha256.slice(0, 8),
      sha.slice(0, 8),
      state.nav,
      state.steer,
      state.brake,
      state.line,
    )
  }
  // Warm the changed on-demand traffic pack separately. Running the ordinary
  // time trial on both sides still checks the user's independent guide setting.
  async function checkStreet(expected) {
    const pack = streetFile(expected)
    const [res] = await Promise.all([
      page.waitForResponse(r => new URL(r.url()).pathname.endsWith('/traffic.pck'), {timeout: 90000}),
      page.goto(street, navigate),
    ])
    const bytes = await res.body()
    const sha = crypto.createHash('sha256').update(bytes).digest('hex')
    assert.equal(res.status(), 200)
    assert.equal(new URL(res.url()).pathname, '/' + pack.path)
    assert.equal(bytes.length, pack.bytes)
    assert.equal(sha, pack.sha256)
    await page.waitForFunction(() => window.__tougeRun?.race?.phase === 'RUNNING' &&
      window.__tougeRun?.traffic?.cars > 0 && !document.querySelector('#launch'), null, { timeout: 90000 })
    const state = await page.evaluate(() => {
      const g = window.__tougeRun
      return {build:g.build.built_utc, track:g.track, car:g.car, traffic:g.traffic, steer:g.controls.steer_level,
        brake:g.controls.brake_level}
    })
    assert.deepEqual([state.build, state.track, state.car, state.steer, state.brake],
      [expected.built_utc, 'TRK-01', 'gt', 4, 1])
    await snap(stage + '-street')
    audit[stage + 'Traffic'] = { file:pack.path, bytes:bytes.length, sha, state }
    assert.deepEqual(audit.errors, [])
    save()
  }
  try {
    await page.goto(new URL('?lang=zh', root).href, navigate)
    await page.locator('[data-launch=settings]').tap({ timeout: 30000 })
    await page.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 90000 })
    await page.waitForTimeout(850)
    await snap('original')
    // R10 grouped the assist steppers in the left column. Keep the R9
    // layout for reproducing the original pre-traffic comparison.
    if (traffic) {
      await tap(273, 145)
      await tap(273, 196)
      await tap(491, 92)
    } else {
      await tap(627, 196)
      await tap(397, 196)
      await tap(556, 68)
    }
    await page.waitForTimeout(1600)
    await snap('configured')
    if (traffic) await checkStreet(previous)
    await readRace(previous)
    await tap(798, 37)
    await page.waitForFunction(() => window.__tougeRun?.paused, null, { timeout: 6000 })
    await snap('waiting')
    const input = readline.createInterface({ input: process.stdin, output: process.stdout, terminal: false })
    try {
      const answer = await input.question('Awaiting verified alias. Send reload when ready.\n', {
        signal: AbortSignal.timeout(900000),
      })
      assert.equal(answer.trim(), 'reload')
    } finally {
      input.close()
    }
    await verifySite(next)
    stage = 'after'
    await readRace(next)
    if (traffic) await checkStreet(next)
    assert.deepEqual(audit.errors, [])
    audit.complete = true
  } catch (err) {
    await snap('interrupted').catch(() => {})
    throw err
  } finally {
    save()
    await browser.close()
  }
}
test().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
