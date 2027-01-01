// Only on loopback. Interrupt the new road's HTTP response after a real finish.
// Reproduce a user cancelling a slow course pack and retrying after a 503.
const {webkit,devices}=require('playwright')
const fs=require('node:fs'), path=require('node:path'), http=require('node:http')
const {once}=require('node:events'), assert=require('node:assert/strict')
const [site,sha,out,...tests]=process.argv.slice(2)
const base=new URL(site)
assert(base.protocol==='http:'&&base.hostname==='127.0.0.1'&&site.endsWith('/'))
const screen={width:844,height:390}
async function run(browser,test) {
  const menu=test.startsWith('menu-')
  const mode=test.replace(/^menu-/,'')
  assert(['cancel','retry','pending','packed'].includes(mode))
  const target=menu?'course_trk17.pck':'course_trk18.pck'
  const evidence={test,requests:[],errors:[],abortLog:[]}
  const server=http.createServer((req,res)=>{
    const url=new URL(req.url,base)
    if(url.origin!==base.origin||!url.pathname.startsWith(base.pathname))return res.writeHead(404).end()
    const file=path.basename(url.pathname)
    if(file.startsWith('course_trk')&&file.endsWith('.pck'))evidence.requests.push(file)
    if(file===target&&!evidence.fault) {
      evidence.fault=Date.now()
      if(test==='retry')return res.writeHead(503).end('temporary loss of course pack')
      res.once('close',()=>evidence.closed=Date.now())
      if(mode==='pending')return
      if(mode==='packed') {
        const z=require('node:zlib').gzipSync('GDPC'+'P'.repeat(8192))
        res.writeHead(200,{'Content-Type':'application/octet-stream','Content-Encoding':'gzip'})
        return res.write(z.subarray(0,z.length-9))
      }
      res.writeHead(200,{'Content-Type':'application/octet-stream','Content-Length':'15000000'})
      return res.write('GDPC')
    }
    const source=http.get(url,{headers:{'accept-encoding':req.headers['accept-encoding']||'identity'}},r=>{
      res.writeHead(r.statusCode,r.headers)
      r.pipe(res)
    })
    source.on('error',()=>res.destroy())
    res.once('close',()=>source.destroy())
  })
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  const start='http://127.0.0.1:'+server.address().port+base.pathname
  const p=await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const shot=key=>p.screenshot({path:path.join(out,test+'-'+key+'.png'),scale:'css'})
  const mark=k=>p.waitForFunction(key=>window.__tougeStartup.marks[key],k,{timeout:8500})
  const state=()=>p.evaluate(()=>{
    const r=window.__tougeRun
    return {build:r?.build?.commit,track:r?.track,phase:r?.race?.phase,place:r?.place,
      kmh:r?.telemetry?.speed_kmh,marks:window.__tougeStartup.marks}
  })
  p.on('pageerror',e=>evidence.errors.push(e.message))
  p.on('console',m=>{
    // Godot logs the rejected fetch even after freeing a cancelled HTTPRequest.
    // Only attribute this exact WebKit message to a subsequent explicit Menu tap.
    // Unhandled errors, faults before the tap and the retry case always fail.
    if(test!=='retry' && evidence.pressed && m.type()==='error' && m.text()==='AbortError: Fetch is aborted') {
      evidence.abortLog.push({message:m.text(),afterPressMs:Date.now()-evidence.pressed})
    } else if(/SCRIPT ERROR|ERROR:|Shader compilation failed|CONTEXT_LOST/i.test(m.text())) {
      evidence.errors.push(m.text().slice(0,140))
    }
  })
  try {
    if(menu) {
      assert.equal((await (await fetch(site+'BUILD_MANIFEST.json')).json()).commit,sha)
      await p.goto(start+'?lang=zh')
      await p.locator('button[data-launch=mode]').tap()
      await p.waitForFunction(()=>window.__tougeStartup?.marks?.engine,null,{timeout:60000})
      await p.waitForTimeout(3900)
      await p.touchscreen.tap(281,123)
      await p.waitForTimeout(1600)
      await p.touchscreen.tap(361,351)
      await p.waitForTimeout(1000)
      await p.touchscreen.tap(166,232)
      for(let i=0;i<80&&!evidence.fault;i++)await p.waitForTimeout(60)
      assert(evidence.fault,'course should be pending before START')
      await shot('selected')
      evidence.start=Date.now()
      await p.touchscreen.tap(426,352)
    } else {
      await p.goto(start+'?track=TRK-17&auto=1&car=gt&ghost=0&lang=zh&s=11050')
      await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='FINISHED',null,{timeout:75000})
      await p.waitForTimeout(1280)
      evidence.source=await state()
      assert.equal(evidence.source.build,sha)
      assert.equal(evidence.source.track,'TRK-17')
      assert.deepEqual(evidence.requests,['course_trk17.pck'])
      await p.touchscreen.tap(422,282)
    }
    if(test==='retry')await mark('pack_error')
    for(let i=0;i<80&&!evidence.fault;i++)await p.waitForTimeout(60)
    assert(evidence.fault)
    await p.waitForTimeout(245)
    await shot('loading')
    evidence.pressed=Date.now()
    await p.touchscreen.tap(733,344)
    if(test!=='retry') {
      await mark('pack_cancelled')
      await p.waitForTimeout(1600)
      await shot('menu')
      while(!evidence.closed&&Date.now()-evidence.pressed<5200)await p.waitForTimeout(50)
      evidence.observed=Date.now()-evidence.pressed
      if(evidence.closed)evidence.lag=evidence.closed-evidence.pressed
      assert(evidence.lag>=0&&evidence.lag<=5000, 'transfer not closed within 5 s of Menu')
      assert.deepEqual(evidence.requests,menu?[target]:['course_trk17.pck','course_trk18.pck'])
    } else {
      await p.waitForFunction(()=>window.__tougeRun?.track==='TRK-18'&&
        window.__tougeRun.race.phase==='RUNNING'&&window.__tougeRun.telemetry.speed_kmh>15,null,{timeout:60000})
      assert.deepEqual(evidence.requests,['course_trk17.pck','course_trk18.pck','course_trk18.pck'])
    }
    await shot('result')
    evidence.final=await state()
    assert.deepEqual(evidence.errors,[])
    assert(evidence.abortLog.length<=1 && evidence.abortLog.every(e=>e.afterPressMs>=0&&e.afterPressMs<=5000))
    if(test!=='retry')assert(evidence.final.marks.pack_cancelled && !evidence.final.marks.pack_error)
    console.log(test,evidence.requests,evidence.final.track,evidence.final.kmh,evidence.lag||0)
  } catch(e) {
    evidence.failure=e.message.slice(0,180)
    await shot('failure').catch(()=>{})
    throw e
  } finally {
    fs.writeFileSync(path.join(out,test+'.json'),JSON.stringify(evidence,null,2)+'\n',{flag:'wx'})
    await p.close()
    server.close()
    server.closeAllConnections()
  }
}
;(async()=>{
  fs.mkdirSync(out,{recursive:true})
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {
    for(const mode of tests.length?tests:['retry','cancel','pending','packed']) {
      try{await run(browser,mode)}
      catch(e){console.error(mode,e.message.slice(0,180)); process.exitCode=1}
    }
  }
  finally { await browser.close() }
})().catch(e=>{ console.error(e);process.exitCode=1 })
