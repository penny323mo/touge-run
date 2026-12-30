// Direct, record-eligible launch. No save, network or engine overrides.
const {webkit,devices}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path')
const [url,out,hour='day']=process.argv.slice(2)
assert(['night','day'].includes(hour))
const screen={width:844,height:390}
;(async()=>{
 const manifest=JSON.parse(fs.readFileSync(path.join(out,'manifest.json')))
 const engine=await webkit.launch({executablePath:process.env.WK})
 try{
 const p=await engine.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
 const errors=[],packs=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.on('response',r=>{const u=new URL(r.url());if(r.status()>=400)errors.push([r.status(),u.pathname]);if(u.pathname.endsWith('.pck'))packs.push(u.pathname)})
 p.on('console',e=>{if(/ERROR:|SCRIPT ERROR|failed to compile|context.lost|incomplete.framebuffer/i.test(e.text()))errors.push(e.text().slice(0,180))})
 const wait=fn=>p.waitForFunction(fn,null,{timeout:130000})
 const take=async name=>{const s=await p.evaluate(()=>{const g=window.__tougeRun;return {version:g.build.built_utc,track:g.track,car:g.car,rev:g.reverse,time:g.weather.time,rain:g.weather.rain,race:g.race,practice:g.coach.practice,paused:g.paused,speed:g.telemetry.speed_kmh,pos:g.telemetry.pos,quality:g.quality}});console.log(name,s.version,s.track,s.race.valid,s.race.phase,s.race.progress,s.speed);await p.screenshot({path:path.join(out,name+'.png'),scale:'css'});return s}
 const target=url+'?lang=zh&track=TRK-15&car=gt&time='+hour+'&weather=clear&v='+manifest.commit.slice(0,8)
 await p.goto(target,{waitUntil:'domcontentloaded',timeout:90000})
 await wait(()=>window.__tougeRun?.race?.phase==='COUNTDOWN'&&!document.querySelector('#launch'))
 const grid=await take('grid')
 assert(grid.race.valid&&!grid.practice&&!grid.rev&&grid.race.progress===0&&grid.track==='TRK-15'&&grid.car==='gt'&&grid.version===manifest.built_utc&&grid.time===hour&&!grid.rain)
 await wait(()=>window.__tougeRun.race.phase==='RUNNING')
 await p.keyboard.down('ArrowUp')
 await wait(()=>window.__tougeRun.telemetry.speed_kmh>62)
 const moving=await take('off-line')
 await p.keyboard.up('ArrowUp')
 assert(moving.race.progress>0&&moving.race.valid)
 await p.touchscreen.tap(810,33);await wait(()=>window.__tougeRun.paused)
 const pause=await take('pause')
 assert(packs.some(n=>n.includes(manifest.commit.slice(0,8))&&n.endsWith('/course_trk15.pck')))
 assert.deepEqual(errors,[])
 fs.writeFileSync(path.join(out,'direct-lap.json'),JSON.stringify({target,engine:engine.version(),grid,moving,pause,packs,errors},null,2)+'\n')
 }finally{await engine.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
