// Observe the actual driving HUD at entry to Lisboa. No save injection or paused frames.
const {webkit,devices}=require('playwright'),fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const [site,out,...pick]=process.argv.slice(2)
const views={phone:[844,390,3],small:[667,375,2],tablet:[960,720,2],fold:[686,797,2],wide:[1280,720,1],english:[944,665,1]}
;(async()=>{
 const browser=await webkit.launch({executablePath:process.env.WK})
 const m=await(await fetch(site+'BUILD_MANIFEST.json')).json()
 fs.mkdirSync(out,{recursive:true})
 try{
 for(const k of pick.length?pick:Object.keys(views)){
  const [width,height,dpr]=views[k],screen={width,height},errs=[]
  const touch=k!=='wide',lang=k==='english'?'en':'zh'
  const query='?lang='+lang+'&track=TRK-15&car=gt&s=1480&time=day&weather=clear&auto=1&ghost=0'
  const p=await browser.newPage({...(touch?devices['iPhone 13']:{}),viewport:screen,screen,deviceScaleFactor:dpr})
  p.on('pageerror',e=>errs.push(e.message))
  p.on('response',r=>{if(r.status()>=400)errs.push(r.status())})
  try{
   await p.goto(site+query,{waitUntil:'domcontentloaded'})
   await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:90000})
   await p.waitForFunction(()=>{const c=window.__tougeRun?.coach?.cue;return c?.metres>0&&c.metres<=98&&c.tight},null,{timeout:33000})
   const sample=()=>p.evaluate(()=>{const g=window.__tougeRun;return {coach:g.coach.cue,version:g.build.built_utc,time:g.race.time_ms,speed:g.telemetry.speed_kmh,pos:g.telemetry.pos,quality:g.quality,layout:g.touch.layout}})
   const a=await sample()
   await p.screenshot({path:path.join(out,k+'.png'),scale:'css'})
   const b=await sample()
   fs.writeFileSync(path.join(out,k+'.json'),JSON.stringify({screen,dpr,touch,query,a,b,sha:m.build_sha256,engine:browser.version(),errors:errs},null,2)+'\n')
   console.log(k,a.time,a.coach,b.coach)
   assert.equal(a.version,m.built_utc);assert.deepEqual(errs,[]);assert(a.speed>5&&a.coach.target>0&&b.coach.target>0)
  }catch(e){console.log(await p.evaluate(()=>{const g=window.__tougeRun;return [g?.race?.time_ms,g?.coach,g?.telemetry?.pos]}))
   await p.screenshot({path:path.join(out,k+'-diagnostic.png'),scale:'css'});throw e
  }finally{await p.close()}
 }
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
