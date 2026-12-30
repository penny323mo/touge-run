// Follow the actual gallery anchors to a non-recorded practice or a timed race.
// WebKit uses an empty website data store for each entry, without init scripts.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs'), path = require('node:path')
const [site, evidence, reference, ...targets] = process.argv.slice(2)
const gallery = process.env.GUIA_GALLERY || 'guia'
assert(['guia','mandarin'].includes(gallery))
const screen = {width:844, height:390}
async function enter(browser, build, key) {
  const timed = key === 'race'
  const shot = timed ? 'start' : key
  const expected = JSON.parse(fs.readFileSync(path.join(reference,shot+'.json')))
  assert.equal(expected.a.build,build.built_utc)
  const page = await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const errors = [], packs = []
  page.on('pageerror', e => errors.push(e.message))
  page.on('console', m => {
    if (/ERROR:|SCRIPT ERROR|failed to compile|context.lost|incomplete.framebuffer/i.test(m.text()))
      errors.push(m.text().slice(0,180))
  })
  page.on('response', r => {
    const uri = new URL(r.url())
    if (r.status() >= 400) errors.push([r.status(),uri.pathname])
    if (uri.pathname.endsWith('.pck')) packs.push(uri.pathname)
  })
  const sample = () => page.evaluate(() => {
    const run = window.__tougeRun
    return {version:run.build.built_utc, track:run.track, car:run.car, kmh:run.telemetry.speed_kmh,
      pos:run.telemetry.pos, valid:run.race.valid, time:run.race.time_ms, phase:run.race.phase}
  })
  try {
    await page.goto(site+gallery+'.html'+(timed?'':'#'+shot),{waitUntil:'domcontentloaded'})
    await page.locator('#status').waitFor({state:'hidden',timeout:90000})
    if(!timed) assert.equal(new URL(page.url()).hash,'#'+shot)
    await page.locator(timed ? 'a.race' : '#sample').tap({timeout:30000})
    const dest = site + (timed ? '?lang=zh&track=TRK-15&car=gt' : expected.query)
    await page.waitForURL(dest,{waitUntil:'domcontentloaded',timeout:45000})
    if (timed) await page.waitForFunction(()=>window.__tougeRun?.race?.phase === 'COUNTDOWN',null,{timeout:90000})
    await page.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' &&
      !document.querySelector('#launch') && window.__tougeRun.race.time_ms > 1250,null,{timeout:90000})
    // Match the settled screenshot window, including the suspension on banked turns.
    const start = await sample()
    assert.equal(start.version,build.built_utc)
    assert.equal(start.track,'TRK-15')
    assert.equal(start.car,'gt')
    assert.equal(start.valid,timed)
    assert.equal(start.kmh,0)
    assert.deepEqual(start.pos,expected.a.pos)
    assert(packs.some(p=>p.endsWith('/course_trk15.pck')))
    await page.keyboard.down('ArrowUp')
    await page.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>30,null,{timeout:15000})
    await page.keyboard.up('ArrowUp')
    const moving=await sample()
    assert.equal(moving.valid,timed)
    assert.notDeepEqual(moving.pos,start.pos)
    await page.screenshot({path:path.join(evidence,key+'-driving.png'),scale:'css'})
    assert.deepEqual(errors,[])
    fs.writeFileSync(path.join(evidence,key+'.json'),JSON.stringify({
      engine:browser.version(),dest,sha:build.build_sha256,start,moving,packs,errors
    },null,2)+'\n')
    console.log(key,start.pos,'valid',start.valid,moving.kmh,'km/h')
  } finally {await page.close()}
}
;(async()=>{
  assert(targets.length)
  fs.mkdirSync(evidence,{recursive:true})
  const build=await (await fetch(site+'BUILD_MANIFEST.json')).json()
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {for (const target of targets) await enter(browser,build,target)}
  finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
