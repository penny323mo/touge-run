// Compare actual desktop drivers' views without altering render state.
// Native WebKit timestamps bracket the exposure. Day, night and rain use
// separate contexts so no quality preference leaks between the captures.
const {webkit} = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const [site,out,...selection] = process.argv.slice(2)
const tests = {
  bridge: [1404], reverse: [4735,true], earlier: [1321], forecourt: [1204],
  overcast: [1404,false,'day','rain'], night: [1404,false,'night','clear'],
  reverseRain: [4735,true,'night','rain']
}
const read = page => page.evaluate(()=>{
  const g = window.__tougeRun, c = document.getElementById('canvas')
  return {build:g.build.built_utc,track:g.track,car:g.car,phase:g.race.phase,
    speed:g.telemetry.speed_kmh,pos:g.telemetry.pos,t:g.race.time_ms,
    q:g.quality,canvas:[c.width,c.height]}
})
async function take(browser,build,key){
  const [id,quality] = key.split('-')
  assert(['high','low'].includes(quality))
  const [s,rev=false,time='day',weather='clear']=tests[id]
  const query='?lang=zh&track=TRK-15&car=gt&s='+s+'&ghost=0&time='+time+'&weather='+weather+'&quality='+quality+(rev?'&dir=rev':'')
  const viewport={width:1280,height:720}
  const p=await browser.newPage({screen:viewport,viewport,deviceScaleFactor:1,hasTouch:false,isMobile:false})
  const errors=[]
  p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/ERROR:|SCRIPT ERROR|Shader compilation|context.lost|incomplete.framebuffer/i.test(m.text()))errors.push(m.text().slice(0,180))})
  try{
    await p.goto(site+query,{waitUntil:'domcontentloaded',timeout:80000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.time_ms>=1200&&window.__tougeRun.race.phase==='RUNNING'&&!window.__tougeRun.paused&&!document.querySelector('#launch'),null,{timeout:90000})
    const a=await read(p)
    await p.screenshot({path:path.join(out,key+'.png')})
    const b=await read(p)
    const data={key,query,engine:browser.version(),sha:build.build_sha256,a,b,errors}
    fs.writeFileSync(path.join(out,key+'.json'),JSON.stringify(data,null,2)+'\n')
    console.log(key,a.build,JSON.stringify(a.q),a.pos,errors.length)
    assert.equal(a.build,build.built_utc)
    assert.equal(a.track,'TRK-15')
    assert.equal(a.car,'gt')
    assert(a.speed<0.2&&b.speed<0.2)
    assert.deepEqual(a.canvas,[1280,720])
    assert.deepEqual(a.q,b.q)
    assert.deepEqual(errors,[])
    assert.equal(a.q.shadows,quality==='high'&&time==='day')
    assert.equal(a.q.fx,quality==='high')
    assert.equal(a.q.render_scale,quality==='high'?1:.75)
  }finally{await p.close()}
}
;(async()=>{
  fs.mkdirSync(out,{recursive:true})
  const build=await(await fetch(site+'BUILD_MANIFEST.json')).json()
  const browser=await webkit.launch({executablePath:process.env.WK})
  const names=selection.length?selection:['bridge','reverse','overcast','night','reverseRain'].flatMap(k=>[k+'-high',k+'-low'])
  try {for(const key of names)await take(browser,build,key)}
  finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
