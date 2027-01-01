// Diagnostic runs only. Capture real WebKit game callbacks / WebGL activity
// around the opening bends. Exclude this extra work from whole-race comparisons.
const {webkit,devices}=require('playwright')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const [site,sha,file,mode='callbacks',sector='opening']=process.argv.slice(2)
assert(['callbacks','calls'].includes(mode))
assert(['opening','finish'].includes(sector))
const closing=sector==='finish'
assert(new URL(site).hostname==='127.0.0.1'&&site.endsWith('/'))
assert(!fs.existsSync(file))
const query='?track=TRK-17&car=gt&auto=1&ghost=0&lang=zh&time=day&weather=clear'+(closing?'&s=11050':'')
;(async()=>{
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {
    const viewport={width:844,height:390}
    const p=await browser.newPage({...devices['iPhone 13'],viewport,screen:viewport,deviceScaleFactor:3})
    const errors=[]
    p.on('pageerror',e=>errors.push(e.message))
    p.on('response',r=>{if(r.status()>=400)errors.push([new URL(r.url()).pathname,r.status()])})
    p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,180))})
    await p.addInitScript(({detailed,closing})=>{
      const raf=window.requestAnimationFrame.bind(window)
      const log={frames:[],calls:[],audio:[],compiles:[],firstDraw:[]}
      const gl=WebGL2RenderingContext.prototype
      const used=new WeakSet()
      const now=()=>performance.now()
      let current=null,recording=null
      function trace(name) {
        const f=gl[name]
        if(typeof f!=='function')return
        gl[name]=function(...args) {
          const detail=recording
          if(name==='useProgram')current=args[0]
          if(name.startsWith('draw')&&current&&!used.has(current)) {
            used.add(current)
            const r=window.__tougeRun
            if(r?.race?.phase==='RUNNING')log.firstDraw.push([now(),r.race.time_ms,r.run.progress,name])
          }
          if(name==='compileShader'||name==='linkProgram') {
            const r=window.__tougeRun
            if(r?.race?.phase==='RUNNING')log.compiles.push([now(),r.race.time_ms,r.run.progress,name])
          }
          if(!detail)return f.apply(this,args)
          const t=now()
          const v=f.apply(this,args)
          const cost=now()-t
          if(detail.firstGlMs===undefined)detail.firstGlMs=t-detail.wall
          detail.lastGlMs=t+cost-detail.wall
          detail.glMs+=cost
          detail.calls++
          if(name.startsWith('draw'))detail.draws++
          if(cost>=3 || /tex(Image|SubImage)2D|getBufferSubData|readPixels/.test(name)) {
            log.calls.push([t,cost,detail.progress,name,args.slice(0,6).map(v=>typeof v==='number'?v:null)])
          }
          return v
        }
      }
      if(detailed) {
        // Observe only call duration and buffer dimensions in the test page.
        // No samples, storage, or other tabs are read.
        for(const [type,name] of [
          ['BaseAudioContext','createBuffer'],['BaseAudioContext','createBufferSource'],
          ['AudioBuffer','copyToChannel'],['AudioBufferSourceNode','start']
        ]) {
          const proto=window[type]?.prototype
          const f=proto?.[name]
          if(typeof f!=='function')continue
          proto[name]=function(...args){
            if(!recording)return f.apply(this,args)
            const t=now()
            const value=f.apply(this,args)
            const cost=now()-t
            const buffer=this.buffer??(name==='createBuffer'?value:null)
            log.audio.push([t,cost,name,buffer?.length,this.context?.state??this.state])
            return value
          }
        }
        let snapshot=window.__tougeRun
        Object.defineProperty(window,'__tougeRun',{
          configurable:true,enumerable:true,
          get(){return snapshot},
          set(value){
            if(recording)recording.publishMs=now()-recording.wall
            snapshot=value
          }
        })
        for (const name of ['bindBuffer','bindTexture','bindFramebuffer','bindVertexArray','bindBufferBase',
          'bufferData','bufferSubData','copyBufferSubData','clear','useProgram','compileShader','linkProgram',
          'texImage2D','texSubImage2D','renderbufferStorageMultisample','texStorage2D','drawArrays','drawElements',
          'drawElementsInstanced','drawArraysInstanced','getBufferSubData','finish','flush','clientWaitSync',
          'readPixels','getError','getQueryParameter','getProgramParameter','blitFramebuffer','invalidateFramebuffer',
          'uniformMatrix4fv','uniform4fv','uniform1i','vertexAttribPointer','activeTexture','enable','disable'])trace(name)
      }
      window.requestAnimationFrame=fn=>raf(time=>{
        const pre=window.__tougeRun
        if(!(pre?.race?.phase==='RUNNING'||(closing && pre?.race?.phase==='FINISHED'))||pre.race.time_ms>40000)return fn(time)
        const t=now()
        const row={wall:t,dt:0,game:pre.race.time_ms,progress:pre.run.progress,glMs:0,calls:0,draws:0}
        if(detailed && (closing?pre.run.progress>.992:(pre.race.time_ms>15700 && pre.race.time_ms<21300)))recording=row
        try{return fn(time)}
        finally{
          recording=null
          row.dt=now()-t
          row.post=window.__tougeRun.race.time_ms
          row.phase=window.__tougeRun.race.phase
          if(row.dt>=3||row.post!==row.game||row.draws>0)log.frames.push(row)
        }
      })
      window.twiskProbe=log
    },{detailed:mode==='calls',closing})
    await p.goto(site+query,{waitUntil:'domcontentloaded',timeout:75000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' && !window.__tougeRun.paused,null,{timeout:60000})
    const data=await p.evaluate(async closing=>{
      let flag=0
      const ticks=[],flow=[]
      let flow_key=''
      await new Promise(resolve=>{
        const frame=()=>{
          const r=window.__tougeRun
          const ms=r.race.time_ms
          const snap=r.corner_exit
          if(snap) {
            const key=[snap.clean,snap.slides,snap.group,snap.active].join(',')
            if(key!==flow_key) {
              flow_key=key
              flow.push([performance.now(),ms,r.run.progress,{...snap},r.tyre_fx?.exit_sounds])
            }
          }
          ticks.push([performance.now(),ms,r.run.progress,r.telemetry.speed_kmh,r.telemetry.wall_hits])
          if(r.race.phase==='FINISHED'&&!flag)flag=performance.now()
          if(closing ? (flag && performance.now()-flag>=1100)||ms>=36000 : ms>=25000)resolve()
          else requestAnimationFrame(frame)
        }
        requestAnimationFrame(frame)
      })
      const r=window.__tougeRun
      return {flag,track:r.track,build:r.build.commit,car:r.car,race:r.race,quality:r.quality,log:window.twiskProbe,ticks,flow}
    },closing)
    const ticks=data.ticks
    const longest=ticks.slice(1).map((r,i)=>[r[0]-ticks[i][0],...r]).sort((a,b)=>b[0]-a[0]).slice(0,10)
    const expensive=data.log.frames.slice().sort((a,b)=>b.dt-a.dt).slice(0,8)
    fs.writeFileSync(file,JSON.stringify({mode,query,version:browser.version(),errors,longest,expensive,...data})+'\n',{flag:'wx'})
    assert.equal(data.build,sha)
    assert.deepEqual(errors,[])
    assert.equal(data.track,'TRK-17')
    assert.equal(data.car,'gt')
    assert(ticks.length>(closing?180:650) && !ticks.some(t=>t[4]))
    if(closing)assert(data.flag && data.race.phase==='FINISHED' && !data.race.valid)
    assert(data.log.frames.length>20)
    assert(data.flow.length)
    if(mode==='calls')assert(data.log.frames.some(row=>row.draws>0))
    console.log(sha.slice(0,8),mode,'highest dt',longest[0],'longest callback',expensive[0])
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
