// Scripted steering is identical on both exports. Shoot separately from FPS tests.
const {webkit,devices}=require('playwright'), fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const [url,dir,...which]=process.argv.slice(2)
assert(['localhost','127.0.0.1'].includes(new URL(url).hostname))
async function run(browser,mode){
  const viewport={width:844,height:390}
  const p=await browser.newPage({...devices['iPhone 13'],viewport,screen:viewport,deviceScaleFactor:3})
  const errors=[], samples=[], file=n=>path.join(dir,mode+'-'+n)
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,226))})
  const shot=async(label)=>{
    const x=await p.evaluate(()=>{
      const g=window.__tougeRun
      return {ms:g.race.time_ms,kmh:g.telemetry.speed_kmh,track:g.track,pos:g.telemetry.pos,traffic:g.traffic,
        paused:g.paused,build:g.build.built_utc,enabled:g.coach.enabled,near:g.nearby}
    })
    await p.screenshot({path:file(label+'.jpg'),quality:97,scale:'css'})
    samples.push({label,...x})
    console.log(mode,label,x.ms,x.kmh,x.traffic.hits,x.traffic.closing)
    return x
  }
  try{
    const opts='?lang=zh&track=TRK-01&car=gt&time=dusk&traffic=1&auto=1&ghost=0'+(mode==='hood'?'&view=hood':'')
    await p.goto(url+opts,{waitUntil:'domcontentloaded'})
    await p.waitForFunction(()=>window.__tougeRun?.race.phase==='RUNNING',null,{timeout:45000})
    const until=t=>p.waitForFunction(x=>window.__tougeRun.race.time_ms>=x,t,{timeout:14000})
    for(const time of [3150,4500,5200,5600,5950,6340,6650,7080]){
      await until(time)
      const f=await shot(String(time))
      if(mode==='pause' && time===5950){
        await p.keyboard.press('p')
        await p.waitForTimeout(390)
        const paused=await shot('pause')
        assert(paused.paused && !paused.traffic.closing)
        await p.keyboard.press('p')
      }
    }
    if(mode!=='before'){
      const warned=samples.filter(s=>s.traffic.closing>0)
      assert(warned.length>=2,'warning timeline')
      assert(warned[0].ms<=6020 && !warned[0].traffic.hits)
      assert(!samples[0].traffic.closing&&!samples.at(-1).traffic.closing)
    }
    assert.equal(samples.at(-1).traffic.hits,1)
    assert.deepEqual(errors,[])
  } finally{
    fs.writeFileSync(file('approach.json'),JSON.stringify({errors,samples},null,2))
    await p.context().close()
  }
}
;(async()=>{
  fs.mkdirSync(dir,{recursive:true})
  const browser=await webkit.launch()
  try{for(const m of which) await run(browser,m)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
