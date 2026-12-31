// Delay one optional car pack to expose the first frame after the title.
// The server still supplies every original file. No change to game state.
const { chromium, webkit, devices } = require('playwright')
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const [base, dir] = process.argv.slice(2)
const { cycleFrom } = require('./garage-catalog.cjs')
assert.equal(new URL(base).hostname, '127.0.0.1')

async function test(browser, engine, car, manifest) {
  const viewport = { width: 844, height: 390 }
  const p = await browser.newPage({
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
  })
  const errors = []
  const requests = []
  const name = engine + '-' + car
  const shot = (suffix) =>
    p.screenshot({ path: path.join(dir, name + '-' + suffix + '.jpg'), quality: 98, scale: 'css' })
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 170))
  })
  p.on('request', (r) => {
    const file = path.basename(new URL(r.url()).pathname)
    if (file.endsWith('.pck')) requests.push(file)
  })
  p.on('response', (r) => {
    if (r.status() >= 400) errors.push([path.basename(r.url()), r.status()])
  })
  const pack = 'car_' + car + '.pck'
  let resume
  const wait = new Promise((resolve) => {
    resume = resolve
  })
  await p.route('**/' + pack, async (r) => {
    await wait
    await r.continue()
  })
  try {
    const asset = p.waitForResponse((r) => r.url().endsWith('/' + pack), { timeout: 75000 })
    await p.goto(base + '?garage=' + car + '&lang=zh', { waitUntil: 'domcontentloaded' })
    await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 60000 })
    await shot('first')
    await p.waitForTimeout(560)
    await shot('held')
    assert.deepEqual(
      requests.filter((u) => u.startsWith('car_')),
      [pack],
    )
    resume()
    const response = await asset
    await response.finished()
    await p.waitForTimeout(1420)
    await shot('loaded')
    const marks = await p.evaluate(() =>
      performance
        .getEntriesByType('mark')
        .filter((m) => m.name.startsWith('touge-'))
        .map((m) => [m.name, Math.round(m.startTime)]),
    )
    assert.deepEqual(errors, [])
    // Paging the picker does not truncate the 360-degree carousel. GT is
    // bundled; the final car prefetches just its unbundled neighbour.
    const order = cycleFrom(car)
    const neighbours = [order[0], order.at(-2)].filter((id) => id !== 'gt').map((id) => 'car_' + id + '.pck')
    assert.deepEqual(requests.filter((u) => u.startsWith('car_')).sort(), [pack, ...neighbours].sort())
    const expected = manifest.files.find((f) => f.path.endsWith('/' + pack))
    assert(expected)
    const bytes = (await response.body()).length
    assert.equal(bytes, expected.bytes)
    fs.writeFileSync(
      path.join(dir, name + '.json'),
      JSON.stringify({ engine, car, build: manifest.build_sha256, requests, marks, bytes, errors }, null, 2) +
        '\n',
    )
    console.log(name, bytes, requests.length, 'packs')
  } finally {
    resume()
    await p.close()
  }
}

;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json()
  for (const engine of ['webkit', 'chromium']) {
    const browser =
      engine === 'webkit' ? await webkit.launch() : await chromium.launch({ channel: 'chromium' })
    try {
      for (const car of ['liner', 'tofu', 'moto']) await test(browser, engine, car, manifest)
    } finally {
      await browser.close()
    }
  }
})().catch((err) => {
  console.error(err)
  process.exitCode = 1
})
