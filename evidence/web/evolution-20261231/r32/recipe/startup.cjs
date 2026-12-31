// Compare unmodified local web builds in fresh mobile browser contexts.
// No intercepted requests or game-clock controls. Keep the first (coldest) run.
const {webkit,chromium,devices}=require('playwright')
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const [url,out,engine,...tests]=process.argv.slice(2)
const screen={width:844,height:390}
const target=new URL(url)
assert.equal(target.hostname,'127.0.0.1')
fs.mkdirSync(out,{recursive:true})

async function run(browser,race) {
  const [key,route,sky,car='gt']=race.split('-')
  const page=await browser.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
  const errors=[], packs=[], consolePacks=[]
  page.on('pageerror',e=>errors.push(e.message))
  page.on('console',e=>{
    const line=e.text()
    if (/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST|shader error/i.test(line)) errors.push(line.slice(0,140))
    if (/\[packs\]/.test(line)) consolePacks.push(line.slice(0,140))
  })
  page.on('response',r=>{
    const name=path.basename(new URL(r.url()).pathname)
    if (r.status()>=400) errors.push([name,r.status()])
    if (name.endsWith('.pck')) packs.push([name,r.status()])
  })
  const u=new URL(key+'/touge-run/',target)
  const meta=await (await fetch(new URL('BUILD_MANIFEST.json',u))).json()
  const file=path.join(out,race+'.json')
  assert(!fs.existsSync(file))
  const q='?track=TRK-'+route+'&car='+car+'&auto=1&ghost=0&lang=zh&time='+(sky==='rain'?'night':'day')+'&weather='+sky
  try {
    await page.goto(u.href+q,{waitUntil:'domcontentloaded',timeout:90000})
    await page.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' && !window.__tougeRun.paused &&
        !document.querySelector('#launch') && window.__tougeRun.telemetry.speed_kmh>=30,null,{timeout:90000})
    const d=await page.evaluate(()=>{
      const run=window.__tougeRun
      const marks=Object.fromEntries(performance.getEntriesByType('mark')
        .filter(m=>m.name.startsWith('touge-')).map(m=>[m.name.slice(6),Math.round(m.startTime)]))
      const requests=performance.getEntriesByType('resource').filter(r=>r.name.endsWith('.pck'))
        .map(r=>[new URL(r.name).pathname.split('/').pop(),Math.round(r.startTime),
                 Math.round(r.responseEnd),r.encodedBodySize,r.decodedBodySize])
      return {track:run.track,car:run.car,build:run.build.built_utc,quality:run.quality,speed:run.telemetry.speed_kmh,
        canvas:[document.querySelector('#canvas').width,document.querySelector('#canvas').height],marks,requests}
    })
    const m=d.marks
    const stages={engine:m.engine,load:m.packs-m.engine,scene:m.built-m.packs,warm:m.warmed-m.built,
      countdown:m.driving-m.warmed,drive:m.driving}
    fs.writeFileSync(file,JSON.stringify({race,engine,version:browser.version(),q,...d,stages,errors,packs,consolePacks},null,2)+'\n')
    assert.deepEqual(errors,[])
    assert.equal(d.build,meta.built_utc)
    assert.equal(d.track,'TRK-'+route)
    assert.equal(d.car,car)
    assert(stages.load>0 && stages.scene>0 && stages.warm>0 && stages.countdown>=2850)
    assert.equal(packs.filter(r=>r[0]==='course_trk'+route+'.pck' && r[1]===200).length,1)
    assert.equal(packs.filter(r=>r[0].startsWith('course_')).length,1)
    console.log(engine,race,d.build,JSON.stringify(stages),JSON.stringify(d.requests.slice(-2)))
  } finally {await page.close()}
}
;(async()=>{
  const browser=engine==='webkit'?await webkit.launch({executablePath:process.env.WK}):await chromium.launch({channel:'chromium'})
  try{for(const test of tests) await run(browser,test)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
