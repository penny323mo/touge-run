// Real unmodified mobile Chromium drive, no test-clock overrides. Capture the
// compositor surface directly so small details do not pass through WebM first.
// Timing samples align the film only and must not be used as frame-rate data.
const { chromium, devices } = require('playwright')
const assert = require('node:assert/strict')
const path = require('node:path'), fs = require('node:fs')
const crypto = require('node:crypto')
const [site,expected,out,light,from,course='16'] = process.argv.slice(2)
const screen = { width:844, height:390 }
const night = light==='night', start = Number(from)
const markers = {'15':[4440,4470,4490,4510,4530,4550,4570,4600],'16':[145,400,640]}
assert(['day','night'].includes(light) && Object.hasOwn(markers,course) && markers[course].includes(start))
assert.equal(new URL(site).hostname,'127.0.0.1')
const query='?track=TRK-'+course+'&car=gt&time='+light+'&weather='+(night?'rain':'clear')+'&lang=zh&auto=1&ghost=0&s='+start
async function run() {
  const manifest = await (await fetch(site+'BUILD_MANIFEST.json')).json()
  assert.equal(manifest.commit,expected)
  const browser=await chromium.launch({channel:'chromium'})
  const frames=[], samples=[], packs=[], errors=[], images=[]
  const info={screen,dpr:2,browser:browser.version(),game:expected,build:manifest.build_sha256,query,frames,samples,packs,errors}
  fs.mkdirSync(out)
  try {
    const p=await browser.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:info.dpr})
    p.on('pageerror',e=>errors.push(e.message))
    p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|Shader compilation failed|CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,155))})
    p.on('response',r=>{
      const file=path.basename(new URL(r.url()).pathname)
      if(r.status()>=400) errors.push([file,r.status()])
      if(/^course_trk.*\.pck$/.test(file))packs.push([file,r.status()])
    })
    const session=await p.context().newCDPSession(p)
    session.on('Page.screencastFrame',({metadata,sessionId,data})=>{
      session.send('Page.screencastFrameAck',{sessionId}).catch(e=>errors.push(e.message))
      const bytes=Buffer.from(data,'base64')
      const name='frame'+String(frames.length).padStart(4,'0')+'.png'
      frames.push({name,epoch:metadata.timestamp*1000})
      images.push(bytes)
    })
    await p.goto(site+query,{timeout:60000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' && window.__tougeRun?.race?.time_ms>=1650,null,{timeout:85000})
    info.scene=await p.evaluate(()=>{
      const r=window.__tougeRun,c=document.querySelector('canvas')
      return {game:r.build.commit,track:r.track,car:r.car,reverse:r.reverse,light:r.weather.time,canvas:[c.width,c.height]}
    })
    assert.deepEqual({...info.scene,canvas:null},{game:expected,track:'TRK-'+course,car:'gt',reverse:false,light,canvas:null})
    await session.send('Page.startScreencast',{format:'png',everyNthFrame:1,maxWidth:1688,maxHeight:780})
    const launched=Date.now()
    while(Date.now()-launched<30000) {
      const s=await p.evaluate(()=>{
        const r=window.__tougeRun
        return {epoch:performance.timeOrigin+performance.now(),t:r.race.time_ms,
          pos:r.telemetry.pos,kmh:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,
          quality:r.quality,valid:r.race.valid,metres:r.place.metres,current:r.place.current}
      })
      samples.push(s)
      if(s.t>=8430)break
      await p.waitForTimeout(35)
    }
    await session.send('Page.stopScreencast')
    await p.waitForTimeout(150)
    console.log(info.scene,'compositor frames',frames.length,samples.length,'telemetry samples',samples[0].t,samples.at(-1).t)
    assert(samples[0].t<2280 && samples.at(-1).t>=8400 && frames.length>60)
    assert.deepEqual(packs,[['course_trk'+course+'.pck',200]])
    assert.deepEqual(errors,[])
    assert(samples.every(s=>!s.hits&&!s.valid&&s.quality.render_scale===1&&s.quality.msaa===2&&s.quality.fx))
    assert(samples.some(s=>s.kmh>90))
  } finally {
    for(const [i,frame] of frames.entries()) {
      frame.hash=crypto.createHash('sha256').update(images[i]).digest('hex')
      fs.writeFileSync(path.join(out,frame.name),images[i],{flag:'wx'})
    }
    fs.writeFileSync(path.join(out,'run.json'),JSON.stringify(info,null,2)+'\n',{flag:'wx'})
    await browser.close()
  }
}
run().catch(e=>{console.error(e);process.exitCode=1})
