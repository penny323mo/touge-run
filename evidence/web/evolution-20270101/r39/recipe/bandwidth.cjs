// Fresh, unmodified WebKit. Run on loopback with a shared gzip budget. No page route or injected script.
const {webkit,devices}=require('playwright')
const assert=require('node:assert/strict'), fs=require('node:fs'), path=require('node:path')
const [url,folder,key='18',type='direct']=process.argv.slice(2)
assert.equal(new URL(url).hostname,'127.0.0.1')
const query=type==='direct'?'?lang=zh&track=TRK-'+key+'&car=gt&time=night&weather=rain':'?lang=zh'
const chosen={15:'macau',16:'harbour',17:'twisk',18:'tokyo'}
const screen={width:844,height:390}
;(async()=>{
 const manifest=await (await fetch(url+'BUILD_MANIFEST.json')).json()
 const browser=await webkit.launch({executablePath:process.env.WK})
 fs.mkdirSync(folder,{recursive:true})
 const p=await browser.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
 const log=[],errors=[]
 p.on('pageerror',e=>errors.push(e.message.slice(0,163)))
 p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST|Shader compilation failed/i.test(m.text()))errors.push(m.text().slice(0,100))})
 for(const event of ['request','response','requestfailed','requestfinished'])p.on(event,r=>{
    const f=path.basename(new URL(r.url()).pathname)
    if(f.endsWith('.pck')||f.endsWith('.wasm'))log.push([event,f,Date.now(),r.status?.()||r.failure?.()?.errorText||null])
 })
 const shot=key=>p.screenshot({path:path.join(folder,key+'.png'),scale:'css'})
 try {
  await p.goto(url+query,{waitUntil:'domcontentloaded',timeout:90000})
  if(type==='button')await p.locator('[data-launch='+chosen[key]+']').tap()
  await p.waitForFunction(()=>{const m=window.__tougeStartup?.marks;return m?.driving||m?.pack_error||m?.failed},null,{timeout:90000})
  await p.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(()=>done()))))
  const state=await p.evaluate(()=>({marks:window.__tougeStartup.marks,resources:performance.getEntriesByType('resource')
    .filter(r=>/\.(pck|wasm)$/.test(r.name)).map(r=>[r.name.split('/').pop(),r.startTime,r.responseEnd,r.encodedBodySize,r.decodedBodySize])}))
  const record={expected:manifest.commit,version:browser.version(),query,type,state,log,errors}
  if(state.marks.driving) {
    await p.keyboard.down('ArrowUp')
    await p.waitForFunction(()=>window.__tougeRun?.telemetry?.speed_kmh>41,null,{timeout:18000})
    await p.keyboard.up('ArrowUp')
    record.run=await p.evaluate(()=>{const r=window.__tougeRun;return {commit:r.build.commit,track:r.track,car:r.car,
       valid:r.race.valid,hits:r.telemetry.wall_hits,speed:r.telemetry.speed_kmh}})
    await shot('driving')
    assert.equal(record.run.commit,manifest.commit)
    assert(record.run.valid && record.run.speed>40 && !record.run.hits && record.run.track==='TRK-'+key)
  } else {
    await shot('failed')
  }
  fs.writeFileSync(path.join(folder,'result.json'),JSON.stringify(record,null,2)+'\n')
  console.log(type,manifest.commit.slice(0,8),key,state.marks,record.run?.speed,errors)
  assert.deepEqual(errors,[])
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
