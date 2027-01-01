// Run the existing racing Web build in a fresh mobile context. Default is uninstrumented. Set READ_SIZES=1 only for diagnosis.
const {chromium,webkit,devices}=require('playwright')
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const [site,expected,folder,engine,choice='16',entrance='link',brake='pedals']=process.argv.slice(2)
assert(['webkit','chromium'].includes(engine))
assert(!fs.existsSync(folder))
const root=new URL(site)
assert(root.hostname==='127.0.0.1'||site==='https://penny323mo.github.io/touge-run/')
const preset={'15':'macau','16':'harbour','17':'twisk','18':'tokyo'}
assert(preset[choice])
fs.mkdirSync(folder,{recursive:true})
const write=(name,obj)=>fs.writeFileSync(path.join(folder,name),JSON.stringify(obj,null,2)+'\n')
const query=entrance==='link'?'?lang=zh&track=TRK-'+choice+'&car=gt&time=night&weather=rain':'?lang=zh'
async function test() {
 const wk=engine==='webkit'
 const browser=await (wk?webkit.launch({executablePath:process.env.WK}):chromium.launch({channel:'chromium'}))
 const screen={width:844,height:390}
 const p=await browser.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:wk?3:2})
 const readSizes=!!process.env.READ_SIZES
 if(readSizes)await p.addInitScript({path:path.join(__dirname,'reader.js')})
 const errors=[],responses=[]
 p.on('pageerror',e=>errors.push(e.message.slice(0,180)))
 p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST|Shader compilation failed/i.test(m.text()))errors.push(m.text().slice(0,160))})
 p.on('response',r=>{
   const file=path.basename(new URL(r.url()).pathname)
   if(r.status()>=400)errors.push([file,r.status()])
   if(/\.(pck|wasm)$/.test(file))responses.push({file,status:r.status(),coding:r.headers()['content-encoding']||'identity'})
 })
 const snapshot=label=>p.screenshot({path:path.join(folder,label+'.png'),scale:'css'})
 const sample=()=>p.evaluate(()=>{
   const r=window.__tougeRun
   return {speed:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,valid:r.race.valid,phase:r.race.phase,quality:r.quality}
 })
 try {
   await p.goto(site+query,{waitUntil:'domcontentloaded',timeout:90000})
   if(entrance!=='link'){
     if(entrance==='ready')await p.waitForFunction(()=>window.__tougeStartup?.marks?.engine,null,{timeout:120000})
     await p.locator('[data-launch='+preset[choice]+']').tap()
   }
   if (process.env.STOP_AT_PACKS) {
     await p.waitForFunction(()=>window.__tougeStartup?.marks?.packs || window.__tougeStartup?.marks?.pack_error,null,{timeout:readSizes ? 36000 : 30000}).catch(()=>{})
     const info=await p.evaluate(()=>({marks:window.__tougeStartup.marks,reads:window.__r39read,
       samples:performance.getEntriesByType('resource').filter(x=>x.name.endsWith('.pck')).map(x=>[x.name.split('/').pop(),x.decodedBodySize,Math.round(x.responseEnd)])}))
     const result={engine,version:browser.version(),build:expected,query,...info,responses,errors}
     write('samples.json',result)
     await snapshot('phase')
     console.log(engine,choice,result.marks,result.reads?.map(r=>[r.file,r.sizes.length,r.sizes.reduce((a,b)=>a+b,0)]),errors)
     assert(result.samples.some(r=>r[0]==='course_trk'+choice+'.pck'))
     if(readSizes)assert(result.reads.some(r=>r.file==='course_trk'+choice+'.pck'))
     return
   }
   await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' && !window.__tougeRun.paused && !document.querySelector('#launch'),null,{timeout:120000})
   const start=await p.evaluate(()=>{
     const r=window.__tougeRun
     return {build:r.build.commit,track:r.track,car:r.car,rain:r.weather.rain,time:r.weather.time,
       canvas:[document.querySelector('canvas').width,document.querySelector('canvas').height],
       marks:{...window.__tougeStartup.marks},
       resources:performance.getEntriesByType('resource').filter(x=>/\.(pck|wasm|js)$/.test(x.name)).map(x=>({
         file:new URL(x.name).pathname.split('/').pop(),via:x.initiatorType,
         start:Math.round(x.startTime),first:Math.round(x.responseStart),last:Math.round(x.responseEnd),
         network:x.transferSize,encoded:x.encodedBodySize,decoded:x.decodedBodySize
       }))}
   })
   assert.equal(start.build,expected)
   assert.equal(start.track,'TRK-'+choice)
   assert.equal(start.car,'gt')
   assert.equal(start.rain,entrance==='link')
   const cd=wk?null:await p.context().newCDPSession(p)
   const turn=Number(process.env.TURN_PX||0)
   assert(!turn || (choice==='17' && !wk && turn>0 && turn<=52))
   async function hold(name,point,done) {
     const input=pt=>cd?cd.send('Input.dispatchTouchEvent',{type:pt?'touchStart':'touchEnd',touchPoints:pt?[{...pt,id:1}]:[]}):
       (pt?p.keyboard.down(name):p.keyboard.up(name))
     if(turn){
       const stick={x:132,y:316,id:2}, pedal={...point,id:1}
       await cd.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[pedal,stick]})
       await cd.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[pedal,{...stick,x:stick.x-turn}]})
     } else await input(point)
     try {await p.waitForFunction(done,null,{timeout:15000})} finally{await input(null)}
   }
   await hold('ArrowUp',{x:768,y:316},()=>window.__tougeRun.telemetry.speed_kmh>44)
   const driving=await sample()
   assert(driving.speed>40 && driving.valid && !driving.hits)
   if(brake==='pedals')await snapshot('driving')
   await hold('ArrowDown',{x:653,y:330},()=>window.__tougeRun.telemetry.speed_kmh<4)
   const stopped=await sample()
   if(brake==='pedals')await snapshot('braked')
   const m=start.marks
   const result={engine,version:browser.version(),published:site.startsWith('https:'),entrance,query,input:wk?'keyboard':'touch',start,reads:readSizes?await p.evaluate(()=>window.__r39read):undefined,go:m.driving-(m.selected||0),wait:m.packs-m.engine,warm:m.warmed-m.built,driving,stopped,responses,errors}
   if(turn)result.turnLeftPx=turn
   write('result.json',result)
   assert(stopped.speed<6 && stopped.valid && !stopped.hits)
   assert.deepEqual(errors,[])
   const wanted=['course_trk'+choice+'.pck']
   if(choice!=='17')wanted.push('city.pck')
   assert.deepEqual(responses.filter(o=>/^(city|course_|car_|traffic|snow)/.test(o.file)).map(o=>o.file).sort(),wanted.sort())
   assert(responses.every(o=>o.status===200))
   assert(m.driving>m.warmed && m.warmed>m.built && m.built>=m.packs && m.packs>=m.engine)
   console.log(engine,entrance,choice,expected.slice(0,8),m.engine,result.wait,result.warm,result.go,driving.speed,stopped.speed)
 } catch(e) {
   write('exception.json',{name:e.name,message:e.message.slice(0,230),responses,errors})
   await snapshot('error').catch(()=>{})
   throw e
 } finally {await browser.close()}
}
test().catch(e=>{console.error(e);process.exitCode=1})
