// Diagnostic only. Never use instrumented samples as timed lap results.
const {webkit,devices} = require('playwright')
const assert = require('node:assert/strict')
const path = require('node:path')
const fs = require('node:fs')
const [base,dir,scene='day'] = process.argv.slice(2)
assert(['127.0.0.1','localhost'].includes(new URL(base).hostname))
const night = scene.startsWith('night')
const query='?track=TRK-15&car=gt&auto=1&ghost=0&lang=zh&time='+(night?'night&weather=rain':'day&weather=clear')
;(async()=>{
 const browser=await webkit.launch({executablePath:process.env.WK})
 const screen={width:844,height:390}
 try {
  fs.mkdirSync(dir,{recursive:true})
  const p=await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const errors=[]
  p.on('pageerror',err=>errors.push(err.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,120))})
  await p.addInitScript(()=>{
   const proto=WebGL2RenderingContext.prototype
   const programs=new Map(), used=new Set(), drawn=new Set()
   const a=window.approach={newPrograms:[],newGeometry:[],slow:[],frames:[],loading:0,trace:[]}
   let current=0,measuring=false,last,frameTime,n=0
   for(const name of ['useProgram','linkProgram','compileShader','drawArrays','drawElements','drawArraysInstanced','drawElementsInstanced','bufferData','bufferSubData','texSubImage2D','texImage2D','clientWaitSync','flush','finish']){
    const method=proto[name]
    if(!method)continue
    const draw=name.startsWith('draw')
    proto[name]=function(...args){
     const start=measuring?performance.now():0
     const result=method.apply(this,args)
     if(name==='useProgram'){
      if(!programs.has(args[0]))programs.set(args[0],programs.size+1)
      current=programs.get(args[0])
     }else if(draw){
      const count=name.startsWith('drawArrays')?args[2]:args[1]
      const code=current*10000000+count
      if(!used.has(current)){
       used.add(current)
       if(measuring)a.newPrograms.push([frameTime,current,name,count])
      }
      if(!drawn.has(code)){
       drawn.add(code)
       if(measuring)a.newGeometry.push([frameTime,current,name,count])
      }
      if(measuring)n++
     }
     if(measuring){
      const t=performance.now()-start
      if(t>=6)a.slow.push([frameTime,current,name,t])
      if(name==='linkProgram'||name==='compileShader')a.trace.push([frameTime,name])
     }
     return result
    }
   }
   const tick=()=>{
    const now=performance.now(), s=window.__tougeRun
    if(s?.race?.phase==='RUNNING' && !s.paused){
     frameTime=s.race.time_ms
     if(!measuring && frameTime>=36000){
      a.loading=used.size;measuring=true;last=now
     }
     if(measuring)a.frames.push([frameTime,now-last,n,s.run.progress])
     last=now;n=0
     if(frameTime>54500){a.done=true;return}
    }
    requestAnimationFrame(tick)
   }
   requestAnimationFrame(tick)
  })
  await p.goto(base+query,{waitUntil:'domcontentloaded',timeout:70000})
  await p.waitForFunction(()=>window.approach?.done,null,{timeout:115000,polling:450})
  const data=await p.evaluate(()=>({...window.approach,build:window.__tougeRun.build.built_utc}))
  data.errors=errors
  const worst=data.frames.slice().sort((a,b)=>b[1]-a[1]).slice(0,5)
  fs.writeFileSync(path.join(dir,scene+'.json'),JSON.stringify({...data,worst,query})+'\n')
  console.log(data.build,scene,'new GL programs',data.newPrograms.length,'new draw shapes',data.newGeometry.length,'long GL calls',data.slow.length,'longest',worst[0])
  assert.deepEqual(errors,[])
  assert(data.loading>0 && data.frames.length>400)
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
