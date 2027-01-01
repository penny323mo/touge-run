// Actual touch on the normal results button. Only the first load uses a late,
// unranked local start. No storage, race state, or requests are overridden.
const {webkit, devices}=require('playwright')
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const [site,sha,out,...keys]=process.argv.slice(2)
assert(new URL(site).hostname==='127.0.0.1' && site.endsWith('/'))
const fixtures={15:[5860,16],16:[2440,17],17:[11050,18],18:[13600,15]}
async function trial(browser,key) {
  const [id,lang='zh',dir='fwd']=key.split('-')
  const [station,next]=fixtures[id]
  const screen={width:844,height:390}
  const p=await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const shot=when=>p.screenshot({path:path.join(out,key+'-'+when+'.png'),scale:'css'})
  const query='?track=TRK-'+id+'&car=gt&auto=1&ghost=0&lang='+lang+'&time=day&weather=clear&s='+station+(dir==='rev'?'&dir=rev':'')
  let after=false
  const errors=[],courses=[]
  const result={key,version:browser.version(),query,errors,courses,expected:'TRK-'+next}
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|Shader compilation failed|CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,160))})
  p.on('request',r=>{
    const file=path.basename(new URL(r.url()).pathname)
    if(/^course_trk.*pck$/.test(file)) courses.push([file,after?'after':'before'])
  })
  p.on('response',r=>{if(r.status()>=400)errors.push([new URL(r.url()).pathname,r.status()])})
  const sample=()=>p.evaluate(()=>{
    const r=window.__tougeRun
    return {track:r.track,reverse:r.reverse,build:r.build.commit,car:r.car,race:r.race,kmh:r.telemetry.speed_kmh,place:r.place}
  })
  try {
    await p.goto(site+query,{timeout:60000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:70000})
    result.original=await sample()
    assert.equal(result.original.build,sha)
    assert.equal(result.original.track,'TRK-'+id)
    await p.waitForFunction(()=>window.__tougeRun.race.time_ms>=1200,null,{timeout:15000})
    await shot('last')
    await p.waitForFunction(()=>window.__tougeRun.race.phase==='FINISHED',null,{timeout:50000})
    await p.waitForTimeout(1380)
    await shot('results')
    result.finish=await sample()
    assert(!result.finish.race.valid)
    after=true
    await p.touchscreen.tap(422,282)
    await p.waitForFunction(id=>{
      const r=window.__tougeRun
      return r?.track!=='TRK-'+id && r?.race?.phase==='RUNNING' && r.telemetry.speed_kmh>20
    },id,{timeout:60000})
    result.arrival=await sample()
    await shot('next')
    const r=result.arrival
    console.log(key,result.finish.track,'->',r.track,r.kmh,JSON.stringify(courses))
    assert.equal(r.track,result.expected)
    assert.equal(r.reverse,dir==='rev')
    assert.equal(r.car,'gt')
    assert.equal(r.build,sha)
    assert.deepEqual(courses,[['course_trk'+id+'.pck','before'],['course_trk'+next+'.pck','after']])
    assert.deepEqual(errors,[])
  } catch(e) {
    await shot('observed').catch(()=>{})
    result.failure=e.message.split('Call log')[0].slice(0,300)
    throw e
  } finally {
    fs.writeFileSync(path.join(out,key+'.json'),JSON.stringify(result,null,2)+'\n',{flag:'wx'})
    await p.close()
  }
}
;(async()=>{
  fs.mkdirSync(out,{recursive:true})
  assert(keys.length)
  const browser=await webkit.launch({executablePath:process.env.WK})
  try{for(const key of keys)await trial(browser,key)}
  finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
