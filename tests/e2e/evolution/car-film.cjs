// A continuous 720p take of the exported showroom. Only visible menu buttons
// are pressed. Record the game's own WebGL canvas without a system-audio tap.
const { chromium } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [url, output, mode = 'fleet'] = process.argv.slice(2)
assert(['fleet', 'lamps'].includes(mode))
assert(['127.0.0.1', 'localhost'].includes(new URL(url).hostname))
const names = ['coupe', 'muscle', 'sedan', 'tofu', 'hyper', 'pod', 'liner', 'gt']
async function main() {
  fs.mkdirSync(output, { recursive: true })
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', url))).json()
  const b = await chromium.launch({ channel: 'chromium' })
  const errors = [],
    packs = [],
    actions = []
  try {
    const p = await b.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 })
    p.on('pageerror', (e) => errors.push(e.message))
    p.on('console', (e) => {
      if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(e.text()))
        errors.push(e.text().slice(0, 200))
    })
    p.on('response', (r) => {
      if (r.status() >= 400) errors.push([new URL(r.url()).pathname, r.status()])
      if (r.url().endsWith('.pck') && r.ok()) packs.push(path.basename(r.url()))
    })
    await p.goto(url + '?lang=zh&garage=' + (mode === 'lamps' ? 'tofu' : 'coupe'), {
      waitUntil: 'domcontentloaded',
    })
    await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 65000 })
    await p.waitForTimeout(1750)
    const capture = await p.evaluate(() => {
      const canvas = document.querySelector('#canvas')
      const stream = canvas.captureStream(30)
      const recorder = new MediaRecorder(stream, {
        mimeType: 'video/webm;codecs=vp8',
        videoBitsPerSecond: 12000000,
      })
      const clips = []
      recorder.ondataavailable = (e) => {
        if (e.data.size) clips.push(e.data)
      }
      window.closeFilm = () =>
        new Promise((resolve) => {
          recorder.onstop = async () => {
            const file = new Blob(clips, { type: recorder.mimeType })
            const reader = new FileReader()
            reader.onload = () => resolve(reader.result.split(',')[1])
            reader.readAsDataURL(file)
            stream.getTracks().forEach((track) => track.stop())
          }
          recorder.stop()
        })
      recorder.start(500)
      return { width: canvas.width, height: canvas.height, mime: recorder.mimeType }
    })
    const now = Date.now()
    const click = async (label, x, y, ms) => {
      actions.push({ ms: Date.now() - now, label, x, y })
      await p.mouse.click(x, y)
      await p.mouse.move(1190, 115)
      await p.waitForTimeout(ms)
    }
    const shot = async (label) => {
      actions.push({ ms: Date.now() - now, label })
      await p.screenshot({ path: path.join(output, label + '.jpg'), quality: 98, scale: 'css' })
    }
    if (mode === 'lamps') {
      assert(packs.includes('car_tofu.pck'))
      await shot('tofu')
      await p.waitForTimeout(620)
      await click('close pair', 995, 38, 1170)
      await shot('lowered')
      await click('open pair', 995, 38, 1170)
      await shot('raised')
      await click('front', 100, 660, 1150)
      await click('fold front', 995, 38, 880)
      await shot('folded-front')
      await click('raise front', 995, 38, 1250)
      await shot('open-front')
      await click('side', 254, 660, 1270)
      await click('close side', 995, 38, 850)
      await click('open side', 995, 38, 1020)
      await shot('side')
    } else {
      await shot('coupe')
      await p.waitForTimeout(560)
      // Auto-orbit keeps the angle as each model is changed. The next pack
      // is fetched by the game's own adjacent-car prefetch, not the harness.
      await click('orbit', 563, 660, 2460)
      for (const [index, id] of names.entries()) {
        if (index === 0) continue
        if (id !== 'gt') assert(packs.includes('car_' + id + '.pck'), 'next vehicle not fetched: ' + id)
        await click('next', 1220, 360, 1260)
        await shot(id)
        await p.waitForTimeout(1810)
      }
      await click('back to coupe', 1220, 360, 680)
      await click('three-quarter to side', 254, 660, 980)
      await click('road', 822, 37, 1220)
      await shot('mountain')
      await click('studio', 822, 37, 650)
      await click('paint-red', 966, 657, 780)
      await click('plain', 995, 38, 1170)
      await click('front', 100, 660, 1210)
      await shot('finish')
    }
    const bytes = Buffer.from(await p.evaluate(() => window.closeFilm()), 'base64')
    fs.writeFileSync(path.join(output, 'continuous.webm'), bytes)
    fs.writeFileSync(
      path.join(output, 'take.json'),
      JSON.stringify(
        {
          hash: manifest.build_sha256,
          engine: manifest.built_utc,
          capture,
          actions,
          packs,
          errors,
          elapsed: Date.now() - now,
        },
        null,
        2,
      ),
    )
    assert.deepEqual(errors, [])
    assert.deepEqual([capture.width, capture.height], [1280, 720])
    console.log(
      'Continuous showroom recording',
      bytes.length,
      'bytes',
      actions.length,
      'actions',
      errors.length,
      'errors',
    )
  } finally {
    await b.close()
  }
}
main().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
