// Run from the repository root against an unmodified packaged build in an isolated profile.
// Record the WebGL canvas and the game's own digital audio bus only. No input injection in the drive.
const {chromium}=require('playwright'), capture=require(process.cwd()+'/tests/e2e/evolution/capture.cjs')
const fs=require('node:fs'), assert=require('node:assert/strict')
const [site,output,hour='night']=process.argv.slice(2)
assert(['day','night','dusk'].includes(hour))
const fps=30,container='mp4'
const query='?lang=zh&track=TRK-15&car=gt&time='+hour+'&weather=clear&auto=1&ghost=0&quality=high'
const samples=JSON.parse(fs.readFileSync('web/guia.json','utf8')).samples
const size={width:1920,height:1080}
;(async()=>{
 const manifest=await(await fetch(site+'BUILD_MANIFEST.json')).json()
 const browser=await chromium.launch({channel:'chromium',downloadsPath:process.env.TMPDIR})
 try {
 const p=await browser.newPage({viewport:size,screen:size,deviceScaleFactor:1,acceptDownloads:true})
 const errors=[]
 p.on('pageerror',e=>errors.push(String(e)))
 p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
 p.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,256))})
 await capture.arm(p)
 await p.goto(site+query,{waitUntil:'domcontentloaded'})
 const phase=async phase=>p.waitForFunction(phase=>window.__tougeRun?.race?.phase===phase&&!document.querySelector('#launch'),phase,{timeout:phase==='FINISHED'?320000:90000})
 await phase('RUNNING')
 await p.mouse.click(920,290)
 await p.keyboard.press('p')
 await p.waitForTimeout(550)
 await p.screenshot({path:output+'-pause.png'})
 await p.mouse.click(624,881,{delay:95})
 await p.waitForTimeout(450)
 await p.screenshot({path:output+'-music.png'})
 const sample=await p.evaluate(()=>{
   const g=window.__tougeRun, canvas=document.querySelector('canvas')
   return {phase:g.race.phase,paused:g.paused,quality:g.quality,run:g.run,weather:g.weather,telemetry:g.telemetry,canvas:[canvas.width,canvas.height],sound:window.gameAudio?.context.state}
 })
 console.log(JSON.stringify(sample))
 assert.deepEqual(sample.canvas,[size.width,size.height])
 await p.mouse.click(705,595,{delay:80})
 await p.mouse.move(1,1)
 await phase('COUNTDOWN')
 const initial=await p.evaluate(async ({fps,container})=>{
    const port=window.gameAudio
    if(port.context.state!=='running')await port.context.resume()
    const stream=document.querySelector('canvas').captureStream(+fps)
    for(const tr of port.stream.getAudioTracks())stream.addTrack(tr)
    const mime=container==='mp4'?'video/mp4;codecs=avc1.64002a,mp4a.40.2':'video/webm;codecs=vp8,opus'
    const chunks=[], trace=[],rec=new MediaRecorder(stream,{mimeType:mime,videoBitsPerSecond:28500000,audioBitsPerSecond:192000})
    const epoch=performance.now()
    let prev,failed='',active=true
    function sampleNow(){
      if(!active)return
      const x=window.__tougeRun,t=x.telemetry,r=x.race
      if(prev!==x){
        trace.push({wall:Math.round(performance.now()-epoch),phase:r.phase,count:r.countdown,ms:r.time_ms,s:x.run.progress,progress:r.progress,speed:t.speed_kmh,hits:t.wall_hits,resets:t.resets,position:t.pos})
        prev=x
      }
      requestAnimationFrame(sampleNow)
    }
    rec.ondataavailable=e=>{if(e.data.size)chunks.push(e.data)}
    rec.onerror=e=>{failed=String(e.error)}
    rec.start(1000)
    sampleNow()
    window.lapFinish=()=>new Promise(resolve=>{
      active=false
      const duration=performance.now()-epoch
      rec.onstop=()=>{
        const a=document.createElement('a')
        a.href=URL.createObjectURL(new Blob(chunks,{type:'video/'+container}))
        a.download='guia-passage.'+container
        a.click()
        const g=window.__tougeRun
        resolve({duration,trace,audio:port.context.state,failed,build:g.build.built_utc,car:g.car,track:g.track,weather:g.weather,race:g.race,quality:g.quality,telemetry:g.telemetry,run:g.run})
      }
      rec.stop()
    })
    return {mime,starting:trace[0],quality:window.__tougeRun.quality,tracks:stream.getTracks().map(t=>t.kind)}
 },{fps,container})
 console.log('Recording',initial)
 // Start at the real grid. This straight runs due west, from 1040 to 1780 m.
 await p.waitForFunction(x=>window.__tougeRun.telemetry.pos[0]<x,samples[875][0],{timeout:90000})
 const download=p.waitForEvent('download',{timeout:120000})
 const result=await p.evaluate(()=>window.lapFinish())
 const d=await download
 await d.saveAs(output+'.'+container)
 await d.delete()
 const meta={sha:manifest.build_sha256,query,fps:+fps,size,errors,initial,...result}
 fs.writeFileSync(output+'.json',JSON.stringify(meta)+'\n')
 console.log(result.race,result.trace.length,result.duration,errors)
 assert.deepEqual(errors,[]);assert.equal(result.failed,'');assert.equal(result.audio,'running')
 assert.equal(result.track,'TRK-15');assert.equal(result.build,manifest.built_utc)
 assert.deepEqual([...initial.tracks].sort(),['audio','video'])
 assert.equal(initial.starting.count,3)
 assert.equal(result.race.phase,'RUNNING')
 assert(result.trace.every(x=>x.hits===0&&x.resets===initial.starting.resets))
 assert.equal(result.weather.time,hour)
 assert.equal(result.weather.rain,false)
 assert.deepEqual(result.quality,initial.quality)
 const passage=result.trace.filter(x=>x.phase==='RUNNING'&&x.position[0]<=samples[520][0])
 assert(passage.length>=55 && passage.at(-1).position[0]<samples[875][0])
 for(let i=1;i<passage.length;i++)assert(passage[i].position[0]<=passage[i-1].position[0]+.01)
 console.log('Passage',hour,passage[0].wall,passage.at(-1).wall,'ms',passage.length,'positions')
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
