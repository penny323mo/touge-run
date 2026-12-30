const {webkit,devices}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path')
const [url,dir,swap]=process.argv.slice(2)
const screen={width:844,height:390}
;(async()=>{
 fs.mkdirSync(dir,{recursive:true})
 const engine=await webkit.launch({executablePath:process.env.WK})
 try {
  const manifest=await (await fetch(url+'BUILD_MANIFEST.json')).json()
  const p=await engine.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
  const errors=[],packs=[]
  p.on('pageerror',e=>errors.push(e.message))
  p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname]);if(r.url().endsWith('.pck'))packs.push(new URL(r.url()).pathname)})
  p.on('console',e=>{if(/ERROR:|SCRIPT ERROR|failed to compile|context.lost|incomplete.framebuffer/i.test(e.text()))errors.push(e.text().slice(0,240))})
  const shot=name=>p.screenshot({path:path.join(dir,name+'-phone.png'),scale:'css'})
  const wait=async fn=>p.waitForFunction(fn,null,{timeout:90000})
  const tap=async(x,y)=>{await p.touchscreen.tap(x,y);await p.waitForTimeout(400)}
  const sample=()=>p.evaluate(()=>{const d=window.__tougeRun;return {track:d.track,car:d.car,build:d.build.built_utc,phase:d.race.phase,ms:d.race.time_ms,valid:d.race.valid,progress:d.race.progress,speed:d.telemetry.speed_kmh,paused:d.paused,line:d.coach.line}})
  await p.goto(url+'?lang=zh',{waitUntil:'domcontentloaded',timeout:80000})
  await p.locator('[data-launch=macau]').waitFor({state:'visible'})
  const bounds=await p.locator('[data-launch]').evaluateAll(btns=>btns.map(b=>[b.dataset.launch,...['x','y','right','bottom'].map(k=>b.getBoundingClientRect()[k])]))
  for(let [a,x,y,r,b] of bounds){
   assert(x>=0&&y>=0&&r<=844&&b<=390,JSON.stringify([a,x,y,r,b]))
   for(let [other,u,v,w,h] of bounds)if(a!==other)assert(x>=w||r<=u||b<=v||y>=h,a+' and '+other)
  }
  await shot('launch')
  // Optional, local-only release handover. The original tab stays on its
  // real URL and requests its packs from the replacement HTTP tree.
  let switchedTo
  if(swap) {
   assert.equal(new URL(url).hostname,'127.0.0.1')
   await wait(()=>window.__tougeStartup?.marks?.engine)
   const base=fs.realpathSync(process.env.TMPDIR)+path.sep
   const link=path.resolve(swap)
   assert(fs.realpathSync(path.dirname(link)).startsWith(base))
   assert(fs.lstatSync(link).isSymbolicLink() && fs.lstatSync(link+'.next').isSymbolicLink())
   assert(fs.realpathSync(link+'.next').startsWith(base))
   assert(!packs.some(s=>s.endsWith('/course_trk15.pck')))
   fs.renameSync(link+'.next',link)
   const newer=await (await fetch(url+'BUILD_MANIFEST.json')).json()
   assert.notEqual(newer.build_sha256,manifest.build_sha256)
   switchedTo=newer.build_sha256
   assert(manifest.files.some(f=>f.path===newer.previous_runtime+'.pck'))
  }
  await p.locator('[data-launch=macau]').tap()
  for (const number of [3,2,1]) {
   await p.waitForFunction(n=>window.__tougeRun?.race?.countdown===n && !document.querySelector('#launch'),number,{timeout:60000})
   if(number===3) {await shot('briefing');await p.waitForTimeout(500)}
   await shot('light'+number)
  }
  await wait(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'))
  const start=await sample()
  console.log('GO',start.track,start.valid,start.build,start.line)
  assert.equal(start.track,'TRK-15');assert.equal(start.build,manifest.built_utc);assert(start.valid)
  await shot('go')
  await tap(811,35)
  await wait(()=>window.__tougeRun.paused)
  await shot('pause')
  await tap(543,317)
  await shot('controls')
  await tap(514,97)
  await tap(330,350)
  await tap(422,158)
  await p.waitForTimeout(550)
  const on=await sample()
  await shot('line')
  console.log('LINE',on.line,'paused',on.paused)
  assert(!on.paused&&on.line!==start.line)
  await p.keyboard.down('ArrowUp')
  await wait(()=>window.__tougeRun.telemetry.speed_kmh>42)
  await p.keyboard.up('ArrowUp')
  const moving=await sample()
  await shot('moving')
  await tap(811,35);await tap(331,214)
  await wait(()=>window.__tougeRun.race.phase==='COUNTDOWN')
  const restart=await sample()
  assert(restart.valid&&restart.progress===0&&restart.line===on.line)
  assert(packs.some(s=>s.endsWith('/course_trk15.pck')))
  assert.deepEqual(errors,[])
  fs.writeFileSync(path.join(dir,'launcher.json'),JSON.stringify({version:engine.version(),sha:manifest.build_sha256,switchedTo,bounds,packs,start,on,moving,restart,errors},null,2))
  console.log('PASS driving',moving.speed,'restart',restart.phase,restart.progress,'errors',errors.length)
 } finally {await engine.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
