// Two fresh, sequential mobile Chromium runs for the illustration only.
// Measure launch separately without the recorder. Never send automated laps to standings.
const {chromium,devices}=require('playwright')
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const [a,b,out]=process.argv.slice(2)
const screen={width:844,height:390}
const query='?lang=zh&track=TRK-18&car=gt&time=night&weather=rain&auto=1&ghost=0'
async function run(addr,tag) {
  assert.equal(new URL(addr).hostname,'127.0.0.1')
  const expected=(await (await fetch(addr+'BUILD_MANIFEST.json')).json()).commit
  const browser=await chromium.launch({channel:'chromium'})
  const context=await browser.newContext({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:2,recordVideo:{dir:out,size:screen}})
  const p=await context.newPage()
  const video=p.video(), errors=[], files=[]
  p.on('pageerror',e=>errors.push(e.message))
  p.on('response',r=>{
    if(r.status()>=400)errors.push([path.basename(r.url()),r.status()])
    if(r.url().endsWith('.pck'))files.push([path.basename(r.url()),r.status(),r.headers()['content-encoding']])
  })
  try {
    // Short green leader before navigation. Trim the leader from both recordings.
    await p.setContent('<style>body{background:rgb(0,255,0)}</style>')
    await p.waitForTimeout(600)
    await p.goto(addr+query,{waitUntil:'domcontentloaded',timeout:60000})
    const started=await p.evaluate(()=>performance.timeOrigin)
    await p.waitForFunction(()=>performance.now()>29500,null,{timeout:42000})
    const data=await p.evaluate(()=>{
      const r=window.__tougeRun
      return {ms:Math.round(performance.now()),marks:window.__tougeStartup.marks,
        clips:performance.getEntriesByType('resource').filter(e=>e.name.endsWith('.pck')).map(e=>[
          new URL(e.name).pathname.split('/').pop(),e.decodedBodySize,Math.round(e.responseEnd)]),
        build:r?.build?.commit,track:r?.track,phase:r?.race?.phase,valid:r?.race?.valid,
        speed:r?.telemetry?.speed_kmh,hits:r?.telemetry?.wall_hits}
    })
    await p.screenshot({path:path.join(out,tag+'.png'),scale:'css'})
    fs.writeFileSync(path.join(out,tag+'.json'),JSON.stringify({browser:browser.version(),started,query,expected,data,files,errors},null,2)+'\n')
    console.log(tag,data.marks,data.speed,data.hits,errors)
    assert.equal(files.filter(r=>r[0]==='course_trk18.pck'&&r[1]===200).length,1)
    if (tag==='after') {
      assert.equal(data.build,expected)
      assert.equal(data.track,'TRK-18')
      assert.equal(data.phase,'RUNNING')
      assert(!data.valid && data.speed>40 && !data.hits)
    }
    assert.deepEqual(errors,[])
  } finally {
    await context.close()
    await video.saveAs(path.join(out,tag+'.webm'))
    await video.delete()
    await browser.close()
  }
}
;(async()=>{
  fs.mkdirSync(out)
  await run(a,'before')
  await run(b,'after')
})().catch(e=>{console.error(e);process.exitCode=1})
