// Exercise the real WebKit launcher, on-demand packs and first drive.
// Run with node tests/web/special_launch.cjs URL output-folder [choice ...]
const { webkit, devices } = require('playwright')
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const [base, out, ...choices] = process.argv.slice(2)
const routes = { macau: 15, harbour: 16, twisk: 17, tokyo: 18 }
const sizes = { wide: [844,390], compact: [667,375], tall: [390,844], short: [568,320] }

async function drive(browser, manifest, key) {
  const [choice, size='wide', lang='zh'] = key.split('-')
  const [width, height] = sizes[size]
  const screen = {width,height}
  const p = await browser.newPage({...devices['iPhone 13'], viewport:screen, screen, deviceScaleFactor:3})
  const errors = [], packs = []
  const shot = when => p.screenshot({path:path.join(out,key+'-'+when+'.png'),scale:'css'})
  p.on('pageerror', e=>errors.push(e.message))
  p.on('console', m=>{
    if (/SCRIPT ERROR|ERROR:|Shader compilation failed/.test(m.text())) errors.push(m.text().slice(0,200))
  })
  p.on('response', r=>{
    const file = new URL(r.url()).pathname
    if (file.endsWith('.pck')) packs.push([path.basename(file),r.status()])
    if (r.status()>=400) errors.push([file,r.status()])
  })
  try {
    await p.goto(base+'?lang='+lang,{waitUntil:'domcontentloaded',timeout:90000})
    await p.waitForFunction(()=>window.__tougeStartup?.marks?.engine,null,{timeout:120000})
    await shot('menu')
    const bad = await p.locator('[data-launch]').evaluateAll(buttons=>buttons.filter(b=>{
      const r=b.getBoundingClientRect()
      return r.top<0 || r.bottom>innerHeight+.5 || r.left<0 || r.right>innerWidth+.5 ||
        b.scrollWidth>b.clientWidth+1 || b.scrollHeight>b.clientHeight+1 ||
        document.elementFromPoint(r.left+r.width/2,r.top+r.height/2)!==b
    }).map(b=>b.dataset.launch))
    assert.deepEqual(bad,[],key+' offscreen or clipped controls '+bad.join(','))
    assert(!packs.some(([n])=>/^course_trk1[5-9]/.test(n)), 'special course downloaded before selection')
    if (choice==='menu') return
    const id = routes[choice]
    assert(id,'unknown route')
    await p.locator('[data-launch='+choice+']').tap()
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:120000})
    await p.keyboard.down('ArrowUp')
    await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>42,null,{timeout:30000})
    await p.keyboard.up('ArrowUp')
    const sample=await p.evaluate(()=>{
      const s=window.__tougeRun
      return {track:s.track,car:s.car,game:s.build.built_utc,valid:s.race.valid,speed:s.telemetry.speed_kmh,
        hits:s.telemetry.wall_hits,quality:s.quality,marks:window.__tougeStartup.marks}
    })
    await shot('moving')
    const report={engine:browser.version(),screen,sha:manifest.build_sha256,packs,sample,errors}
    fs.writeFileSync(path.join(out,key+'.json'),JSON.stringify(report,null,2)+'\n')
    assert.equal(sample.game,manifest.built_utc)
    assert.equal(sample.track,'TRK-'+id)
    assert.equal(sample.car,'gt')
    assert(sample.valid && sample.hits===0)
    assert.deepEqual(packs.filter(([n])=>/^course_trk/.test(n)),[['course_trk'+id+'.pck',200]])
    assert.deepEqual(errors,[])
    console.log('DRIVE',key,sample.track,sample.speed,sample.quality.msaa)
  } catch(e) {
    console.error(key,errors.slice(0,6),packs)
    await shot('error').catch(()=>{})
    throw e
  } finally { await p.close() }
}

;(async()=>{
  const manifest=await (await fetch(base+'BUILD_MANIFEST.json')).json()
  fs.mkdirSync(out,{recursive:true})
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {
    for(const key of choices.length?choices:['tokyo','harbour','twisk','macau','menu-tall','menu-short-en','menu-compact']) {
      await drive(browser,manifest,key)
    }
  } finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1})
