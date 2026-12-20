const { webkit } = require('playwright')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')
const [source, out] = process.argv.slice(2)
const local = !/^http/.test(source)
const url = local ? pathToFileURL(path.resolve(source)).href : source
assert(local || ['127.0.0.1', 'localhost'].includes(new URL(url).hostname))
async function main() {
  fs.mkdirSync(out, { recursive: true })
  const b = await webkit.launch()
  const errors = []
  try {
    const p = await b.newPage({ viewport: { width: 1260, height: 870 } })
    p.on('pageerror', (e) => errors.push(e.message))
    p.on('response', (r) => {
      if (r.status() >= 400) errors.push([r.url(), r.status()])
    })
    const load = () =>
      p.evaluate(async () => {
        await Promise.all([...document.images].map((i) => i.decode()))
      })
    const capture = async (name, opts = {}) => {
      await load()
      assert(await p.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
      await p.screenshot({ path: path.join(out, name + '.jpg'), quality: 97, fullPage: true, ...opts })
    }
    await p.goto(url)
    await capture('desktop')
    assert.equal(await p.locator('#title').textContent(), 'V8 MUSCLE')
    const zoom = p.locator('#zoom')
    const projections = () =>
      p
        .locator('.frame img')
        .evaluateAll((images) =>
          images.map((el) => [getComputedStyle(el).transform, getComputedStyle(el).transformOrigin]),
        )
    const closeup = await projections()
    assert.deepEqual(closeup[0], closeup[1])
    assert.match(closeup[0][0], /^matrix\(2, /)
    await p.setViewportSize({ width: 390, height: 844 })
    await capture('mobile-cars')
    await zoom.click()
    assert.equal((await projections())[0][0], 'none')
    await capture('mobile-full')
    await zoom.click()
    await p.setViewportSize({ width: 1260, height: 870 })
    await p.locator('#views button').nth(1).click()
    await p.locator('#toggle').click()
    const r = await p.locator('#split').boundingBox()
    await p.mouse.move(r.x + r.width * 0.5, r.y + r.height * 0.5)
    await p.mouse.down()
    await p.mouse.move(r.x + r.width * 0.33, r.y + r.height * 0.5, { steps: 10 })
    await p.mouse.up()
    const value = Number(await p.locator('#split').inputValue())
    assert(value > 27 && value < 39, 'split drag ' + value)
    await capture('drag')
    await p.locator('#next').click()
    assert.equal(await p.locator('#title').textContent(), 'SPORT COUPE')
    assert.match(await p.locator('#drive').getAttribute('href'), /garage=coupe$/)
    await p.setViewportSize({ width: 844, height: 390 })
    const inView = () =>
      p.evaluate(() =>
        ['drive', 'previous', 'next', 'choose', 'zoom'].every((id) => {
          const b = document.getElementById(id).getBoundingClientRect()
          return b.bottom <= innerHeight && b.width >= 44 && b.height >= 44
        }),
      )
    await capture('landscape-cars')
    assert(await inView(), '844x390 car actions out of view')
    await p.setViewportSize({ width: 667, height: 375 })
    await capture('compact-cars')
    assert(await inView(), '667x375 car actions out of view')
    await p.locator('button[data-type=scenes]').click()
    assert(await zoom.isHidden())
    assert.equal((await projections())[0][0], 'none')
    await p.setViewportSize({ width: 390, height: 844 })
    await capture('vertical')
    await p.locator('#toggle').click()
    await p.setViewportSize({ width: 844, height: 390 })
    await capture('landscape')
    const total = await p.evaluate(async () => {
      for (const entry of data.rows)
        for (const file of entry.files) {
          const image = new Image()
          image.src = file
          await image.decode()
          if (image.naturalWidth !== 844 || image.naturalHeight !== 390) throw Error('wrong size for ' + file)
        }
      return data.rows.length
    })
    await p.setViewportSize({ width: 1220, height: 660 })
    for (const mode of ['fleet', 'front', 'lights']) {
      await p.goto(url + '?sheet=' + mode)
      await capture(mode)
    }
    assert.deepEqual(errors, [])
    console.log(total, 'source pairs, slider', value, '%, WebKit desktop, mobile and contact sheets')
    fs.writeFileSync(path.join(out, 'result.json'), JSON.stringify({ total, value, errors }, null, 2))
  } finally {
    await b.close()
  }
}
main().catch((e) => {
  console.error(e.stack?.slice(0, 450))
  process.exitCode = 1
})
