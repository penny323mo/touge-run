// Private, disposable, real WebKit profile. Only the first (parked) attempt
// is artificially constrained. No save injection or automation in game code.
// The race uses the same TRK-01 geometry as tests/e2e/evolution/run-player.cjs.
const {webkit,devices}=require('playwright')
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const [site,dir,mode='recover']=process.argv.slice(2)
assert(['127.0.0.1','localhost'].includes(new URL(site).hostname))
const screen={width:844,height:390}
const query='?lang=zh&track=TRK-01&car=gt&time=day&weather=clear&ghost=0'
const road=[]
let x=0,z=0,h=0
for(const row of fs.readFileSync('game/resources/tracks/trk01.gd','utf8').split('const SEGMENTS: Array = [')[1].split('\n]')[0].split('\n')){
  const item=row.match(/\[".*?\]/)?.[0]
  if(!item)continue
  const [type,r,a]=JSON.parse(item)
  const len=type==='S'?r:r*a*Math.PI/180,k=type==='S'?0:(type==='L'?1:-1)/r,n=Math.round(len/2),ds=len/n
  for(let i=0;i<n;i++){
    road.push({x,z,h,k})
    x-=Math.sin(h+ds*k/2)*ds
    z-=Math.cos(h+ds*k/2)*ds
    h+=ds*k
  }
}
const wrap=a=>Math.atan2(Math.sin(a),Math.cos(a))
;(async()=>{
  fs.mkdirSync(dir,{recursive:true})
  const browser=await webkit.launch({executablePath:process.env.WK})
  const p=await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const evidence={engine:browser.version(),screen,query,mode,synthetic:'first parked page only. One callback per four animation frames',errors:[],log:[],events:[],samples:[]}
  p.on('pageerror',e=>evidence.errors.push(e.message.slice(0,150)))
  p.on('response',r=>{if(r.status()>=400)evidence.errors.push([r.status(),new URL(r.url()).pathname])})
  p.on('console',m=>{
    if(/quality: phone step|warm-up [0-9]+ ms/.test(m.text()))evidence.log.push(m.text())
    if(/ERROR:|SCRIPT ERROR|failed to compile|context.lost|incomplete.framebuffer/i.test(m.text()))evidence.errors.push(m.text().slice(0,160))
  })
  const read=()=>p.evaluate(()=>{
    const r=window.__tougeRun,t=r.telemetry
    return {build:r.build.built_utc,phase:r.race.phase,valid:r.race.valid,best:r.best_ms,t:r.race.time_ms,progress:r.race.progress,
        pos:t.pos,speed:t.speed_kmh,hits:t.wall_hits,yaw:t.yaw_rate,slip:t.slip_angle_deg,quality:r.quality,controls:r.controls}
  })
  const shot=async name=>{
    const s=await read()
    evidence.events.push({name,...s})
    fs.writeFileSync(path.join(dir,'check.json'),JSON.stringify(evidence,null,2)+'\n')
    console.log(name,s.phase,s.t,s.quality,s.hits)
    await p.screenshot({path:path.join(dir,name+'.png'),scale:'css'})
    return s
  }
  const wait=(fn,ms=60000)=>p.waitForFunction(fn,null,{polling:140,timeout:ms})
  const grid=async(url)=>{
    const started=performance.now()
    await p.goto(url,{waitUntil:'domcontentloaded',timeout:65000})
    await wait(()=>window.__tougeRun?.race?.phase==='COUNTDOWN'&&!window.__tougeRun.paused&&!document.querySelector('#launch'))
    ;(evidence.loadMs??=[]).push(Math.round(performance.now()-started))
  }
  try{
    await p.addInitScript(()=>{
      if(location.hash!=='#budget-test')return
      const native=window.requestAnimationFrame.bind(window)
      window.requestAnimationFrame=cb=>native(function pass(t){
        if(window.__tougeRun?.race?.phase!=='RUNNING'){cb(t);return}
        native(()=>native(()=>native(cb)))
      })
    })
    await grid(site+query+'#budget-test')
    const first=await shot('fresh')
    assert(first.valid&&first.quality.render_scale===1)
    await wait(()=>window.__tougeRun?.quality?.fx===false,32000)
    const low=await shot('loaded')
    assert(low.quality.render_scale<0.45)
    await p.waitForTimeout(1900)
    await p.goto('about:blank')
    await grid(site+query)
    const start=await shot('next')
    assert(start.quality.render_scale===low.quality.render_scale)
    assert(!start.quality.fx&&start.valid)
    if(mode==='calibration')return
    await wait(()=>window.__tougeRun.race.phase==='RUNNING')
    let index=0,prev=null,last=-1
    const held=new Set()
    const set=async(k,on)=>{
      if(held.has(k)===on)return
      if(on)held.add(k);else held.delete(k)
      await p.keyboard[on?'down':'up'](k)
    }
    let stopped=0
    for(let j=0;j<3400;j++){
      const s=await read()
      if(s.phase==='FINISHED')break
      if(s.t===last){await p.waitForTimeout(36);continue}
      last=s.t
      const [px,,pz]=s.pos,v=s.speed/3.6
      let dist=Infinity,next=index
      for(let n=Math.max(index-10,0);n<Math.min(index+32,road.length);n++){
        const d=Math.hypot(px-road[n].x,pz-road[n].z)
        if(d<dist){dist=d;next=n}
      }
      index=next
      const look=road[Math.min(index+Math.round((10+.7*v)/2),road.length-1)]
      let heading=road[index].h
      if(prev&&Math.hypot(prev[0]-px,prev[1]-pz)>.7){
        heading=Math.atan2(prev[0]-px,prev[1]-pz)+s.slip*Math.PI/180+s.yaw*.15
      }
      const a=wrap(heading-Math.atan2(px-look.x,pz-look.z))
      let speed=27
      for(let n=index;n<Math.min(index+52,road.length);n++){
        speed=Math.min(speed,Math.sqrt(6.15/Math.max(.0001,Math.abs(road[n].k))+11*Math.max(0,(n-index)*2-7)))
      }
      await set('ArrowUp',v<speed-.1)
      await set('ArrowDown',v>speed+1.5)
      await set('ArrowLeft',a<-.095)
      await set('ArrowRight',a>.095)
      if(s.t>4500&&v<1.5)stopped++;else stopped=0
      if(stopped>13)throw Error('car stopped at '+index)
      evidence.samples.push([s.t,index,s.speed,s.hits,Number(dist.toFixed(2)),s.quality.render_scale])
      if(evidence.samples.length%160===0)console.log('driving',s.t,s.progress,index,s.hits)
      prev=[px,pz]
      await p.waitForTimeout(56)
    }
    for(const key of [...held])await set(key,false)
    await p.waitForTimeout(1820)
    const result=await shot('finish')
    assert.equal(result.phase,'FINISHED')
    assert.equal(result.quality.render_scale,start.quality.render_scale)
    assert(result.best>0&&result.valid)
    await p.evaluate(trace=>{
      const times=[],epochs=[]
      const begin=performance.now()
      let last=begin
      const input=[]
      window.gridIntervals={times,epochs,input}
      for(const name of ['pointerdown','pointerup','touchstart','touchend','click']){
        addEventListener(name,()=>input.push([name,+(performance.now()-begin).toFixed(2)]),{capture:true,passive:true})
      }
      // Optional, separate diagnostic. Measure only during the transition.
      // This mode is not used to report steady driving frame times.
      if(trace){
        const gl={calls:{},long:[]}
        window.gridIntervals.gl=gl
        const proto=WebGL2RenderingContext.prototype
        for(const key of ['compileShader','linkProgram','getProgramParameter','getShaderParameter','texImage2D','texSubImage2D',
            'renderbufferStorage','renderbufferStorageMultisample','texStorage2D','createFramebuffer',
            'framebufferTexture2D','checkFramebufferStatus','blitFramebuffer','clientWaitSync','drawElements',
            'drawElementsInstanced','drawArraysInstanced','drawArrays','readPixels','finish','getError']){
          const fn=proto[key]
          if(!fn)continue
          const row=gl.calls[key]={n:0,ms:0,slowest:0}
          proto[key]=function(...args){
            const t0=performance.now(),out=fn.apply(this,args)
            const ms=performance.now()-t0
            row.n++
            row.ms+=ms
            row.slowest=Math.max(row.slowest,ms)
            if(ms>=3)gl.long.push([key,t0-begin,ms])
            return out
          }
        }
      }
      function sample(t){
        const g=window.__tougeRun
        if(t>last)times.push([+(t-begin).toFixed(2),+(t-last).toFixed(2),g.race.phase])
        last=t
        const key=[g.race.phase,g.quality.fx,g.quality.render_scale].join('/')
        if(!epochs.length||epochs[epochs.length-1][1]!==key)epochs.push([+(t-begin).toFixed(1),key])
        if(t-begin<6300)requestAnimationFrame(sample)
      }
      requestAnimationFrame(sample)
    },process.argv.includes('--webgl'))
    if(process.argv.includes('--timeline'))await p.waitForTimeout(640)
    await p.touchscreen.tap(310,282)
    await wait(()=>window.__tougeRun.race.phase==='COUNTDOWN',6000)
    await wait(()=>window.__tougeRun.race.phase==='RUNNING',8000)
    await p.waitForTimeout(3100)
    const after=await shot('retry')
    evidence.retry=await p.evaluate(()=>window.gridIntervals)
    assert.equal(after.best,result.best)
    assert.equal(after.quality.fx,mode==='recover')
    assert.equal(after.quality.msaa,0)
    assert(mode==='recover'?after.quality.render_scale>start.quality.render_scale:after.quality.render_scale===start.quality.render_scale)
    assert.deepEqual(evidence.errors,[])
    console.log('retry max',Math.max(...evidence.retry.times.map(a=>a[1])))
  }catch(err){
    await shot('failure').catch(()=>{})
    throw err
  }finally{
    fs.writeFileSync(path.join(dir,'check.json'),JSON.stringify(evidence,null,2)+'\n')
    await browser.close()
  }
})().catch(e=>{console.error(e);process.exitCode=1})
