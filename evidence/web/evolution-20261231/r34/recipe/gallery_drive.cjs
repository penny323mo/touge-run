// Select a real mobile comparison, then follow its own Play link. No pack
// overrides. Use keyboard acceleration only after the timed race has begun.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const path = require('node:path')
const fs = require('node:fs')
const [url, folder] = process.argv.slice(2)
const manifest = JSON.parse(fs.readFileSync(path.join(folder,'../manifest.json')))
const viewport = {width:844,height:390}
const active = manifest.files.find(x=>x.path.endsWith('.wasm') && !x.path.startsWith(manifest.previous_runtime)).path.split('.')[0]
async function play(browser,station,night) {
  const p = await browser.newPage({...devices['iPhone 13'],screen:viewport,viewport,deviceScaleFactor:3})
  const result = {station,engine:browser.version(),hash:manifest.build_sha256,packs:[],errors:[]}
  const shot = name => p.screenshot({path:path.join(folder,station+'-'+name+'.png'),scale:'css'})
  p.on('response',r=>{
    const name=new URL(r.url()).pathname
    if(r.status()>=400)result.errors.push([name,r.status()])
    if(name.endsWith('.pck'))result.packs.push([name,r.status()])
  })
  p.on('pageerror', e=>result.errors.push(e.message))
  p.on('console', m=>{if(/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST|Shader compilation failed/.test(m.text()))result.errors.push(m.text().slice(0,140))})
  try {
    await p.goto(url+'tokyo.html#'+station,{timeout:90000})
    await p.waitForFunction(()=>document.querySelector('figure')?.getAttribute('aria-busy')==='false'
      && [...document.images].length===2 && [...document.images].every(x=>x.naturalWidth===1584))
    result.label=await p.locator('h1').innerText()
    result.href=await p.locator('#race').getAttribute('href')
    assert(result.label.includes(night?'江戶橋':'日本橋'))
    assert.equal(result.packs.length,0)
    await shot('viewer')
    await p.locator('#race').tap()
    await p.waitForURL(/track=TRK-18/,{timeout:90000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:120000})
    await p.keyboard.down('ArrowUp')
    await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>48,null,{timeout:20000})
    await p.keyboard.up('ArrowUp')
    result.sample=await p.evaluate(()=>{
      const s=window.__tougeRun
      return {game:s.build.built_utc,valid:s.race.valid,track:s.track,car:s.car,reverse:s.reverse,
        speed:s.telemetry.speed_kmh,hits:s.telemetry.wall_hits,weather:s.weather,quality:s.quality}
    })
    await shot('driving')
    const s=result.sample
    assert.equal(s.game,manifest.built_utc)
    assert(s.track==='TRK-18'&&s.car==='gt'&&!s.reverse&&s.valid&&s.speed>42&&!s.hits)
    assert.equal(s.weather.time,night?'night':'day')
    assert.equal(s.weather.rain,night)
    assert(result.packs.every(([name,status])=>name.includes(active)&&status===200))
    assert(result.packs.filter(([name])=>name.endsWith('/course_trk18.pck')).length===1)
    assert.deepEqual(result.errors,[])
    console.log(station,result.label,s.weather.time,s.weather.rain,s.speed)
  } finally {
    fs.writeFileSync(path.join(folder,station+'.json'),JSON.stringify(result,null,2)+'\n')
    await p.close()
  }
}
;(async()=>{
  fs.mkdirSync(folder,{recursive:true})
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {
    await play(browser,9020,false)
    await play(browser,9180,true)
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
