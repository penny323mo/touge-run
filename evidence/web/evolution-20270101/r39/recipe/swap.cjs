// Focused real-socket check of the exported launcher after download readiness.
// Hold WebAssembly until the choice changes, driving only the progress callback.
// This is a fault-injection run. It is *not* a launch timing or normal workload.
const {webkit,devices}=require('playwright')
const assert=require('node:assert/strict'), path=require('node:path'), fs=require('node:fs')
const http=require('node:http'), {once}=require('node:events')
const [url,out]=process.argv.slice(2)
const root=new URL(url)
assert(root.protocol==='http:'&&root.hostname==='127.0.0.1'&&root.pathname.endsWith('/'))
const screen={width:844,height:390}
;(async()=>{
  const supplied=await (await fetch(url+'BUILD_MANIFEST.json')).json()
  const name=supplied.files.find(r=>r.path.startsWith('g_'+supplied.commit.slice(0,8)+'_')&&r.path.endsWith('.wasm')).path
  let unlock,received,ended,held,changedAt
  const blocked=new Promise(resolve=>{unlock=resolve})
  const transfers=[], errors=[]
  const server=http.createServer(async(req,res)=>{
    const uri=new URL(req.url,root)
    if(uri.origin!==root.origin||!uri.pathname.startsWith(root.pathname))return res.writeHead(404).end()
    const file=path.basename(uri.pathname)
    if(uri.pathname.includes('/packs/'))transfers.push(file)
    if(file===name){
      held=true
      await blocked
    }
    if(file==='course_trk15.pck'){
      received=Date.now()
      res.once('close',()=>{ended=Date.now()})
      res.writeHead(200,{'Content-Type':'application/octet-stream'})
      res.write('GDPC')
      return
    }
    const stream=http.get(uri,{headers:{'accept-encoding':req.headers['accept-encoding']||'identity'}},src=>{
      res.writeHead(src.statusCode,src.headers)
      src.pipe(res)
    })
    stream.on('error',()=>res.destroy())
    res.once('close',()=>stream.destroy())
  })
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  const browser=await webkit.launch({executablePath:process.env.WK})
  const p=await browser.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
  const shot=what=>p.screenshot({path:path.join(out,what+'.png'),scale:'css'})
  const wait=async(test,label)=>{
    const first=Date.now()
    while (!test()){
      assert(Date.now()-first<4000,label)
      await new Promise(done=>setTimeout(done,30))
    }
  }
  const select=name=>p.locator('[data-launch='+name+']').tap()
  p.on('pageerror',err=>errors.push(err.message))
  try {
    fs.mkdirSync(out,{recursive:true})
    await p.goto('http://127.0.0.1:'+server.address().port+root.pathname+'?lang=zh',{waitUntil:'domcontentloaded'})
    await wait(()=>held,'expected engine gate')
    await select('macau')
    assert.deepEqual(transfers,[])
    await p.evaluate(()=>window.__tougeStartup.progress(1,1))
    await wait(()=>received,'old course never started')
    await shot('first')
    assert.equal(ended,undefined)
    changedAt=Date.now()
    await select('tokyo')
    await wait(()=>ended,'first selection did not close the HTTP response')
    await wait(()=>transfers.includes('course_trk18.pck'),'second course never started')
    assert.deepEqual(transfers,['course_trk15.pck','course_trk18.pck'])
    await shot('second')
    unlock()
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:60000})
    await p.keyboard.down('ArrowUp')
    await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>41,null,{timeout:12000})
    await p.keyboard.up('ArrowUp')
    const run=await p.evaluate(()=>{const r=window.__tougeRun;return {track:r.track,car:r.car,speed:r.telemetry.speed_kmh,valid:r.race.valid,hits:r.telemetry.wall_hits,commit:r.build.commit}})
    assert(run.commit===supplied.commit && run.track==='TRK-18' && run.car==='gt' && run.valid && !run.hits && run.speed>40)
    assert.deepEqual(transfers,['course_trk15.pck','course_trk18.pck','city.pck'])
    assert.deepEqual(errors,[])
    await shot('driving')
    const result={injected:'engine held, progress(1,1)',version:browser.version(),transfers,firstLifetimeMs:ended-received,closedAfterSelectMs:ended-changedAt,run,errors}
    fs.writeFileSync(path.join(out,'swap.json'),JSON.stringify(result,null,2)+'\n')
    console.log('changed',result.closedAfterSelectMs,run.track,run.speed)
  }finally{
    unlock()
    await browser.close()
    server.close()
    server.closeAllConnections()
  }
})().catch(e=>{console.error(e);process.exitCode=1})
