// Start at the real grid. Observe telemetry, drive with keys and tap the
// pause menu like a player. No save injection or jumps to an arbitrary s.
const {webkit,devices}=require('playwright')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const [site,out,mode='after',...languages]=process.argv.slice(2)
const screen={width:844,height:390}
async function run(engine,lang){
  const route='?lang='+lang+'&track=TRK-01&car=gt&time=day&weather=clear'
  const p=await engine.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
  const errors=[],samples=[]
  const name=(key,ext)=>path.join(out,lang+'-'+key+'.'+ext)
  p.on('pageerror',e=>errors.push(e.message))
  p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
  p.on('console',m=>{if(/ERROR:|SCRIPT ERROR|failed to compile|context.lost|incomplete.framebuffer/i.test(m.text()))errors.push(m.text().slice(0,180))})
  const wait=fn=>p.waitForFunction(fn,null,{timeout:40000})
  const tap=async(x,y)=>{await p.touchscreen.tap(x,y);await p.waitForTimeout(220)}
  const shot=async key=>{
    const row=await p.evaluate(()=>{
      const g=window.__tougeRun
      return {time:g.build.built_utc,track:g.track,race:g.race,paused:g.paused,quality:g.quality,best_ms:g.best_ms,coach:g.coach,speed:g.telemetry.speed_kmh,pos:g.telemetry.pos}
    })
    await p.screenshot({path:name(key,'png'),scale:'css'})
    samples.push({key,...row})
    console.log(lang,key,row.paused,row.coach.pause_bend,row.coach.practice,row.coach.confirm_switch,row.race.phase,row.race.valid,row.race.time_ms,row.pos)
    return row
  }
  try {
    await p.goto(site+route,{waitUntil:'domcontentloaded',timeout:90000})
    await wait(()=>window.__tougeRun?.race?.phase==='COUNTDOWN'&&!window.__tougeRun.paused&&window.__tougeRun.telemetry.pos[1]>100&&!document.querySelector('#launch'))
    const grid=await shot('grid')
    assert(grid.race.valid&&grid.track==='TRK-01'&&!grid.coach.practice)
    await wait(()=>window.__tougeRun.race.phase==='RUNNING')
    await p.keyboard.down('ArrowUp')
    await wait(()=>window.__tougeRun.telemetry.pos[2]<-155)
    await tap(810,33)
    await p.keyboard.up('ArrowUp')
    await wait(()=>window.__tougeRun.paused)
    const offer=await shot('bend')
    assert(offer.paused&&offer.race.valid&&!offer.coach.practice)
    if(mode==='before')return
    assert.equal(offer.coach.pause_bend,1)
    await tap(514,158)
    await wait(()=>window.__tougeRun.coach.confirm_switch)
    const confirm=await shot('confirm')
    assert(confirm.paused&&confirm.coach.confirm_switch&&confirm.race.time_ms===offer.race.time_ms)
    await tap(330,158)
    await wait(()=>!window.__tougeRun.paused)
    await p.keyboard.press('p')
    await wait(()=>window.__tougeRun.paused)
    const resumed=await shot('back')
    assert(resumed.race.valid&&!resumed.coach.confirm_switch&&resumed.coach.pause_bend===1&&resumed.race.time_ms>=confirm.race.time_ms)
    await tap(514,158)
    await tap(514,158)
    await wait(()=>window.__tougeRun.coach.practice&&!window.__tougeRun.paused)
    const drill=await shot('drill')
    assert(!drill.paused&&drill.coach.practice&&!drill.race.valid&&drill.race.phase==='COUNTDOWN')
    await wait(()=>window.__tougeRun.race.phase==='RUNNING')
    await p.keyboard.down('ArrowUp')
    await wait(()=>window.__tougeRun.telemetry.pos[2]<-110)
    const lead=await shot('run-up')
    assert.equal(lead.race.time_ms,0)
    await wait(()=>window.__tougeRun.race.phase==='FINISHED')
    await p.keyboard.up('ArrowUp')
    await p.waitForTimeout(2600)
    const result=await shot('results')
    assert(result.coach.practice&&!result.race.valid&&result.race.time_ms>0&&result.coach.corner&&!result.coach.save_failed)
    await tap(422,282)
    await wait(()=>!window.__tougeRun.coach.practice&&window.__tougeRun.race.phase==='COUNTDOWN'&&window.__tougeRun.telemetry.pos[1]>100)
    const full=await shot('full')
    assert(!full.coach.practice&&full.race.valid&&!full.paused&&full.race.phase==='COUNTDOWN'&&full.race.time_ms===0)
    assert.equal(full.best_ms,grid.best_ms)
    assert.deepEqual(full.race.splits,[])
    assert(full.pos.every((v,k)=>Math.abs(v-grid.pos[k])<.25))
    assert.deepEqual(errors,[])
  } catch(err) {
    await shot('failure').catch(()=>{})
    throw err
  } finally {
    fs.writeFileSync(name('test','json'),JSON.stringify({route,engine:engine.version(),screen,errors,samples},null,2)+'\n')
    await p.close()
  }
}
;(async()=>{
 fs.mkdirSync(out,{recursive:true})
 const engine=await webkit.launch({executablePath:process.env.WK})
 try{for(const l of languages.length?languages:['zh','en'])await run(engine,l)}
 finally{await engine.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
