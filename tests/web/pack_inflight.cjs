// Hold a real HTTP response open on loopback and observe the client closing
// the socket. Do not inject scripts into the game or intercept a public site.
const {webkit,devices}=require('playwright')
const http=require('node:http'), path=require('node:path'), fs=require('node:fs')
const {once}=require('node:events'), assert=require('node:assert/strict')
const [url,out,...cases]=process.argv.slice(2)
const base=new URL(url)
assert(base.protocol==='http:' && base.hostname==='127.0.0.1' && base.pathname.endsWith('/'))
const screen={width:844,height:390}

async function run(browser,mode) {
  const swap=mode==='swap', city=mode==='city', stop=mode==='stop'
  const blocked=swap?'course_trk15.pck':stop?'course_trk17.pck':'course_trk18.pck'
  const requests=[], errors=[]
  let since, closed, unlock, intercepted=false
  const gate=new Promise(resolve=>{unlock=resolve})
  const wait=async(test,label,max=5000)=>{
    const start=Date.now()
    while(!test()){
      assert(Date.now()-start<max,label)
      await new Promise(r=>setTimeout(r,40))
    }
  }
  const server=http.createServer(async(req,res)=>{
    const uri=new URL(req.url,base)
    if (uri.origin!==base.origin || !uri.pathname.startsWith(base.pathname)) return res.writeHead(404).end()
    const file=path.basename(uri.pathname)
    if(uri.pathname.includes('/packs/'))requests.push(file)
    if(swap && file.endsWith('.wasm'))await gate
    if(file===blocked && !since) {
      since=Date.now()
      res.once('close',()=>{closed=Date.now()-since})
      if(stop) {
        res.writeHead(200,{'Content-Type':'application/octet-stream','Content-Length':'11980448'})
        res.write('GDPC')
      }
      return // no headers on the other three cases
    }
    if(city && file==='city.pck' && !intercepted) {
      intercepted=true
      return res.writeHead(503).end('first city request failed')
    }
    const source=http.get(uri,{headers:{'accept-encoding':req.headers['accept-encoding']||'identity'}},r=>{
      res.writeHead(r.statusCode,r.headers)
      r.pipe(res)
    })
    source.on('error',()=>res.destroy())
    res.once('close',()=>source.destroy())
  })
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  const site='http://127.0.0.1:'+server.address().port+base.pathname
  const p=await browser.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST|Shader compilation failed/.test(m.text()))
    errors.push(m.text().slice(0,140))})
  const shot=name=>p.screenshot({path:path.join(out,mode+'-'+name+'.png'),scale:'css'})
  const mark=key=>p.waitForFunction(k=>window.__tougeStartup?.marks?.[k],key,{timeout:40000})
  const frames=()=>p.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve()))))
  try {
    await p.goto(site+'?lang=zh'+(swap?'':'&track=TRK-'+(stop?'17':'18')+'&car=gt&time=day&weather=clear'),{waitUntil:'domcontentloaded'})
    if(swap) {
      await p.locator('[data-launch=macau]').tap()
      await p.waitForTimeout(200)
      assert.deepEqual(requests,[],'no course before the engine files arrive')
      await p.locator('[data-launch=tokyo]').tap()
      assert.deepEqual(requests,[])
      unlock()
    } else if(stop) {
      await mark('engine')
      await wait(()=>since,'missing early request')
      await p.waitForFunction(()=>!document.getElementById('launch'))
      await frames()
      await shot('loading')
      await p.touchscreen.tap(733,344)
      await p.waitForFunction(()=>window.__tougeStartup?.marks?.pack_cancelled,null,{timeout:5500})
      await wait(()=>closed!=null,'partial body still open after Menu')
      await p.waitForTimeout(1300)
      await shot('menu')
      assert.equal(await p.evaluate(()=>!!window.__tougeRun?.race),false)
      assert.equal(requests.filter(n=>n===blocked).length,1)
    } else {
      await mark('pack_error')
      assert(since,'course must be released when the city fails')
      await wait(()=>closed!=null,'course connection still open at error')
      if(!city)assert(closed>=18500 && closed<22500,'unexpected deadline '+closed)
      await frames()
      await shot('retry')
      await p.touchscreen.tap(733,344)
    }
    let result
    if(!stop){
      await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:50000})
      await p.keyboard.down('ArrowUp')
      await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>38,null,{timeout:15000})
      await p.keyboard.up('ArrowUp')
      result=await p.evaluate(()=>({track:window.__tougeRun.track,speed:window.__tougeRun.telemetry.speed_kmh}))
      assert.equal(result.track,'TRK-18')
      if (swap)assert(!requests.includes(blocked))
      assert.equal(requests.filter(n=>n==='course_trk18.pck').length,swap?1:2)
      assert.equal(requests.filter(n=>n==='city.pck').length,city?2:1)
      await shot('driving')
    }
    assert.deepEqual(errors,[])
    const details=await p.evaluate(()=>({build:window.__tougeRun?.build?.commit,marks:window.__tougeStartup.marks}))
    fs.writeFileSync(path.join(out,mode+'.json'),JSON.stringify({mode,requests,socketClosedMs:closed,...details,result,errors},null,2)+'\n')
    console.log(mode,closed,requests,result)
  } catch(error) {
    await shot('error').catch(()=>{})
    console.error(mode,closed,requests,errors)
    throw error
  } finally {
    unlock()
    await p.close()
    server.close()
    server.closeAllConnections()
  }
}
;(async()=>{
  fs.mkdirSync(out,{recursive:true})
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {
    for(const mode of cases.length?cases:['stop','city','swap','deadline'])await run(browser,mode)
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
