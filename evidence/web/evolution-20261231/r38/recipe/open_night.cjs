// Real mobile web route. Fresh Chromium process, no autopilot, cache overrides or GL observers.
// Run with node open_night.cjs <base url> <expected source hash> <new output folder>.
const {chromium, devices} = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const [url, expected, output] = process.argv.slice(2)
const query = '?lang=zh&track=TRK-16&car=gt&time=night&weather=rain'
const published = 'https://penny323mo.github.io/touge-run/'
const site = new URL(url)
assert(url === published || (site.protocol === 'http:' && site.hostname === '127.0.0.1' && site.pathname === '/touge-run/'))
assert(/^[0-9a-f]{40}$/.test(expected) && url.endsWith('/'))
fs.mkdirSync(output)

async function verify() {
  const browser = await chromium.launch({channel:'chromium'})
  try {
    const screen={width:844,height:390}
    const page = await browser.newPage({...devices['iPhone 13'], viewport:screen, screen, deviceScaleFactor:2})
    const errors=[], packs=[]
    page.on('pageerror',e=>errors.push(e.message))
    page.on('console',m=>{
      if (/SCRIPT ERROR|ERROR:|Shader compilation failed|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0,180))
    })
    page.on('response',r=>{
      const file=path.basename(new URL(r.url()).pathname)
      if (r.status()>=400) errors.push([file,r.status()])
      if (file.endsWith('.pck')) packs.push([file,r.status()])
    })
    await page.goto(url+query,{waitUntil:'domcontentloaded',timeout:100000})
    await page.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' &&
      !window.__tougeRun.paused && !document.querySelector('#launch'),null,{timeout:120000})
    const start=await page.evaluate(()=>{
      const r=window.__tougeRun
      return {sample_ms:Math.round(performance.now()),build:r.build.commit,track:r.track,car:r.car,
        night:r.weather.time==='night',rain:r.weather.rain,reverse:r.reverse,
        canvas:[document.querySelector('canvas').width,document.querySelector('canvas').height],
        marks:Object.fromEntries(performance.getEntriesByType('mark').filter(p=>p.name.startsWith('touge-'))
          .map(p=>[p.name,Math.round(p.startTime)]))}
    })
    assert.equal(start.build,expected)
    assert.deepEqual([start.track,start.car,start.night,start.rain,start.reverse],['TRK-16','gt',true,true,false])
    assert.deepEqual(start.canvas,[1688,780])
    const m=start.marks
    assert(m['touge-driving']>m['touge-warmed'] && m['touge-warmed']>m['touge-built'])
    const cdp=await page.context().newCDPSession(page)
    const hold = point => cdp.send('Input.dispatchTouchEvent',{
      type:point?'touchStart':'touchEnd', touchPoints:point?[{...point,id:1}]:[]})
    await hold({x:768,y:316})
    try {
      await page.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>44,null,{timeout:15000})
    } finally { await hold(null) }
    const driving=await page.evaluate(()=>{
      const r=window.__tougeRun
      return {speed:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,valid:r.race.valid,phase:r.race.phase}
    })
    assert(driving.speed>40 && driving.valid && !driving.hits && driving.phase==='RUNNING')
    await page.screenshot({path:path.join(output,'driving.png'),scale:'css'})
    await hold({x:653,y:330})
    try {
      await page.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh<4,null,{timeout:5500})
    } finally { await hold(null) }
    const stopped=await page.evaluate(()=>{
      const r=window.__tougeRun
      return {speed:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,valid:r.race.valid,phase:r.race.phase}
    })
    assert(stopped.speed<6 && stopped.valid && !stopped.hits && stopped.phase==='RUNNING')
    await page.screenshot({path:path.join(output,'braked.png'),scale:'css'})
    assert.deepEqual(errors,[])
    assert.deepEqual(packs.filter(([file])=>file.startsWith('course_')),[['course_trk16.pck',200]])
    const record={browser:browser.version(),published:url===published,query,screen,start,
      warm_ms:m['touge-warmed']-m['touge-built'],go_ms:m['touge-driving'],driving,stopped,packs,errors}
    fs.writeFileSync(path.join(output,'result.json'),JSON.stringify(record,null,2)+'\n',{flag:'wx'})
    console.log(expected.slice(0,8),record.warm_ms,record.go_ms,driving.speed,stopped.speed)
  } finally {
    await browser.close()
  }
}
verify().catch(error=>{console.error(error.message);process.exitCode=1})
