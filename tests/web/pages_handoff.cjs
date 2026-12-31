// Start on the real, currently deployed launcher. Do not select a course until
// the next release is public. No interception, URL overrides, or save import.
const {webkit,devices}=require('playwright')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const [url,folder,expected]=process.argv.slice(2)
const read=async()=> {
  const response=await fetch(url+'BUILD_MANIFEST.json',{signal:AbortSignal.timeout(30000)})
  assert(response.ok, 'manifest '+response.status)
  return await response.json()
}
;(async()=>{
  const next=JSON.parse(fs.readFileSync(expected))
  const old=await read()
  const tag=next.previous_runtime
  assert.notEqual(old.build_sha256,next.build_sha256)
  assert(old.files.some(f=>f.path===tag+'.wasm'))
  fs.mkdirSync(folder,{recursive:true})
  const b=await webkit.launch({executablePath:process.env.WK})
  const screen={width:844,height:390}
  try {
    const p=await b.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
    const packs=[],errors=[]
    const shot=k=>p.screenshot({path:path.join(folder,k+'-phone.png'),scale:'css'})
    p.on('pageerror',e=>errors.push(e.message))
    p.on('response',res=>{
      const file=new URL(res.url()).pathname
      if(file.endsWith('.pck')||file.endsWith('.wasm')) packs.push([file,res.status()])
      if(res.status()>=400) errors.push([file,res.status()])
    })
    await p.goto(url+'?lang=zh',{waitUntil:'domcontentloaded',timeout:90000})
    await p.waitForFunction(()=>window.__tougeStartup?.marks?.engine,null,{timeout:90000})
    await p.locator('[data-launch=macau]').waitFor({state:'visible'})
    await shot('before')
    assert(packs.some(([s])=>s.endsWith('/'+tag+'.wasm')))
    assert(!packs.some(([s])=>s.endsWith('/course_trk15.pck')))
    console.log('Ready for switch',tag,old.build_sha256)
    const started=Date.now()
    for(;;){
      assert(Date.now()-started<1200000,'Release not seen in 20 minutes')
      await new Promise(resolve=>setTimeout(resolve,10000))
      const m=await read().catch(()=>null)
      if(m?.build_sha256===next.build_sha256)break
    }
    assert(!packs.some(([s])=>s.endsWith('/course_trk15.pck')))
    await p.locator('[data-launch=macau]').tap()
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:120000})
    await p.keyboard.down('ArrowUp')
    await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>42,null,{timeout:30000})
    await p.keyboard.up('ArrowUp')
    const sample=await p.evaluate(()=>{
      const s=window.__tougeRun
      return {track:s.track,car:s.car,game:s.build.built_utc,valid:s.race.valid,speed:s.telemetry.speed_kmh}
    })
    assert.equal(sample.game,old.built_utc)
    assert.equal(sample.track,'TRK-15')
    assert(sample.valid && sample.speed>40)
    assert(packs.some(([s,n])=>s.endsWith('/packs/'+tag+'/course_trk15.pck') && n===200))
    assert.deepEqual(errors,[])
    await shot('moving')
    const report={version:b.version(),before:old.build_sha256,after:next.build_sha256,tag,packs,sample,errors}
    fs.writeFileSync(path.join(folder,'handoff.json'),JSON.stringify(report,null,2)+'\n')
    console.log('Verified old tab',sample)
  } finally {
    await b.close()
  }
})().catch(e=>{console.error(e);process.exitCode=1})
