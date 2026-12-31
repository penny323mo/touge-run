// Diagnostic only. Never use instrumented samples as timed lap results.
const {webkit,devices} = require('playwright')
const assert = require('node:assert/strict')
const path = require('node:path')
const fs = require('node:fs')
const [base,dir,scene='day'] = process.argv.slice(2)
assert(['127.0.0.1','localhost'].includes(new URL(base).hostname))
const night = scene.startsWith('night')
const reverse = scene.startsWith('reverse')
const query='?track=TRK-15&car=gt&auto=1&ghost=0&lang=zh&time='+(night?'night&weather=rain':'day&weather=clear')+(reverse?'&dir=rev':'')
;(async()=>{
 const browser=await webkit.launch({executablePath:process.env.WK})
 const screen={width:844,height:390}
 try {
  fs.mkdirSync(dir,{recursive:true})
  const p=await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const errors=[]
  p.on('pageerror',err=>errors.push(err.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,120))})
  await p.addInitScript(reverse=>{
   const proto=WebGL2RenderingContext.prototype
   const programs=new Map(), used=new Set(), drawn=new Set()
   const a=window.approach={surfaces:[],growth:[],newPrograms:[],newGeometry:[],slow:[],frames:[],loading:0,trace:[]}
   let current=0,measuring=false,last,frameTime,n=0
   // Distinguish the very first vertex array submission from shader use.
   // Survey lengths: (18x14x6), (36x14x6), (37x2x6).
   const vaos=new Map(),submitted=new Set()
   let bound=0
   const grow=WebAssembly.Memory.prototype.grow
   WebAssembly.Memory.prototype.grow=function(...args){
     const start=performance.now()
     const old=grow.apply(this,args)
     a.growth.push([frameTime||0, old,args[0],performance.now()-start])
     return old
   }
   const bind=proto.bindVertexArray
   proto.bindVertexArray=function(arr){
     if(arr && !vaos.has(arr))vaos.set(arr,vaos.size+1)
     bound=arr?vaos.get(arr):0
     return bind.call(this,arr)
   }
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
      if ((name==='drawElements'&& count===1512) || (name==='drawArrays'&&(count===3024||count===444))){
       const shape=code*100000+bound
       if(!submitted.has(shape)){
        submitted.add(shape)
        a.surfaces.push([frameTime||0,current,name,count,bound,Math.round(performance.now())])
       }
      }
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
     if(!measuring && frameTime>=(reverse?133000:35000)){
      a.loading=used.size;measuring=true;last=now
     }
     if(measuring)a.frames.push([frameTime,now-last,n,s.run.progress])
     last=now;n=0
     if(frameTime>(reverse?166000:54500)){a.done=true;return}
    }
    requestAnimationFrame(tick)
   }
   requestAnimationFrame(tick)
  },reverse)
  await p.goto(base+query,{waitUntil:'domcontentloaded',timeout:70000})
  await p.waitForFunction(()=>window.approach?.done,null,{timeout:reverse?265000:115000,polling:450})
  const data=await p.evaluate(()=>({...window.approach,build:window.__tougeRun.build.built_utc}))
  data.errors=errors
  const worst=data.frames.slice().sort((a,b)=>b[1]-a[1]).slice(0,5)
  fs.writeFileSync(path.join(dir,scene+'.json'),JSON.stringify({...data,worst,query})+'\n')
  console.log(data.build,scene,'new GL programs',data.newPrograms.length,'new draw shapes',data.newGeometry.length,'long GL calls',data.slow.length,'longest',worst[0])
  assert.deepEqual(errors,[])
  assert(data.loading>0 && data.frames.length>400)
  for(const count of [1512,3024,444])assert(data.surfaces.some(x=>x[3]===count))
  if (scene.includes('verified') || scene.includes('release')) {
    for (const count of [1512,3024,444]) assert(data.surfaces.some(x=>x[0]===0&&x[3]===count))
    assert(!data.surfaces.some(x=>x[0]>0&&(x[3]===1512||x[3]===3024)))
    assert(!data.surfaces.some(x=>x[0]>0&&x[3]===444&&x[0]>(reverse?115000:35000)))
    assert.deepEqual(data.trace,[])
    assert(data.frames.some(f=>f[3]>(reverse ? .66 : .25)))
  }
  console.log('apron: first draws',JSON.stringify(data.surfaces.map(e=>[e[0],e[3],e[4]])))
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1})
