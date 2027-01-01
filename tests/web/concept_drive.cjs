// Follow actual links from the GT comparison in a new WebKit context each time.
// GT is in the base pack. The showroom also prefetches its two neighbours.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {webkit, devices} = require('playwright')
const [site, output, ...wanted] = process.argv.slice(2)
const manifest = JSON.parse(fs.readFileSync(path.resolve(output,'../manifest.json')))
const targets = {
  nose: null,
  brake: ['TRK-15','day',false],
  harbour: ['TRK-16','dusk',false],
  c1: ['TRK-18','night',true],
}
async function open(browser, id) {
  assert(Object.hasOwn(targets,id))
  const viewport = {width:844,height:390}
  const page = await browser.newPage({...devices['iPhone 13'],viewport,screen:viewport,deviceScaleFactor:3})
  const errors = [], packs = []
  const report = {id,viewport,version:browser.version(),build:manifest.commit,packs,errors}
  const capture = label => page.screenshot({path:path.join(output,id+'-'+label+'.png'),scale:'css'})
  page.on('pageerror',e=>errors.push(e.message))
  page.on('console',m=>{
    if (/SCRIPT ERROR|ERROR:|Shader compilation failed|WebGL: CONTEXT_LOST/.test(m.text()))
      errors.push(m.text().slice(0,140))
  })
  page.on('response', r=>{
    const file = path.basename(new URL(r.url()).pathname)
    if (file.endsWith('.pck')) packs.push([file,r.status()])
    if (r.status()>=400) errors.push([file,r.status()])
  })
  try {
    await page.goto(site+'concept.html#'+id,{waitUntil:'domcontentloaded',timeout:90000})
    await page.locator('#stage[aria-busy=false] #photos .moving img').waitFor({state:'visible'})
    assert.equal(await page.locator('#scenes [aria-pressed=true]').getAttribute('data-id'),id)
    assert.deepEqual(packs,[])
    await page.locator('#play').tap()
    await page.waitForURL(url=>url.pathname===new URL(site).pathname,{timeout:60000})
    await page.waitForFunction(()=>!document.querySelector('#launch') && window.__tougeStartup?.marks?.engine,
      null,{timeout:135000})
    if (targets[id]===null) {
      assert.equal(new URL(page.url()).searchParams.get('garage'),'gt')
      // The 3D showroom does not publish race telemetry. Record both eye
      // positions and the outdoor switch for inspection, without script input.
      await page.waitForTimeout(2200)
      await capture('open')
      await page.touchscreen.tap(57,353)
      await page.waitForTimeout(1000)
      await capture('front')
      await page.touchscreen.tap(222,353)
      await page.waitForTimeout(900)
      await capture('rear')
      await page.touchscreen.tap(689,19)
      await page.waitForTimeout(850)
      await capture('road')
      assert(!await page.evaluate(()=>window.__tougeRun?.race?.phase==='RUNNING'))
    } else {
      const [track,hour,rain] = targets[id]
      await page.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:110000})
      await page.keyboard.down('ArrowUp')
      await page.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>45,null,{timeout:25000})
      await page.keyboard.up('ArrowUp')
      const s = report.race = await page.evaluate(()=>{
        const r=window.__tougeRun
        return {game:r.build.commit,track:r.track,car:r.car,time:r.weather.time,rain:r.weather.rain,
          reverse:r.reverse,speed:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,valid:r.race.valid}
      })
      await capture('moving')
      assert.equal(s.game,manifest.commit)
      assert.deepEqual([s.track,s.time,s.rain],[track,hour,rain])
      assert(s.valid && !s.reverse && s.car==='gt' && s.speed>40 && s.hits===0)
    }
    const fleet = packs.filter(([f])=>f.startsWith('car_')).sort()
    if (targets[id]===null) {
      // menu.gd prefetches the adjacent car packs. Completion time varies
      // on the public site, but a request for an unrelated car is an error.
      assert(fleet.every(([f,n])=>['car_coupe.pck','car_moto.pck'].includes(f) && n===200))
      assert.equal(new Set(fleet.map(([f])=>f)).size,fleet.length)
    } else assert.deepEqual(fleet,[])
    assert.deepEqual(packs.filter(([f])=>f.startsWith('course_')),targets[id]===null?[]:
      [['course_'+targets[id][0].toLowerCase().replace('-','')+'.pck',200]])
    assert.deepEqual(errors,[])
    console.log(id, manifest.commit.slice(0,8),report.race||'showroom')
  } finally {
    fs.writeFileSync(path.join(output,id+'.json'),JSON.stringify(report,null,2)+'\n')
    await page.close()
  }
}
;(async()=>{
  fs.mkdirSync(output,{recursive:true})
  const browser = await webkit.launch({executablePath:process.env.WK})
  try { for(const id of wanted.length?wanted:Object.keys(targets)) await open(browser,id) }
  finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1})
