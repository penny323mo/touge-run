// Diagnostic pass only. Keep GL source off the timing path and never publish it.
const { webkit, devices } = require("playwright")
const fs = require("node:fs"), path = require("node:path")
const assert = require("node:assert/strict")
const [base, dir, variant = 'day', expected = 'clean'] = process.argv.slice(2)
assert(['127.0.0.1','localhost'].includes(new URL(base).hostname))
const reverse = variant.startsWith('reverse')
const q = new URLSearchParams({track:'TRK-15',car:'gt',auto:1,ghost:0,lang:'zh',
  s:reverse?3710:1312,time:variant.endsWith('wet')?'night':'day',weather:variant.endsWith('wet')?'rain':'clear'})
if(reverse)q.set('dir','rev')
;(async()=>{
 const browser = await webkit.launch({executablePath:process.env.WK})
 const viewport = {width:844,height:390}
 try {
  const p=await browser.newPage({...devices['iPhone 13'],screen:viewport,viewport,deviceScaleFactor:3})
  const errors=[]
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0,180))})
  fs.mkdirSync(dir,{recursive:true})
  await p.addInitScript(()=>{
    const proto=WebGL2RenderingContext.prototype, old=proto.linkProgram
    window.linkData={warm:0,late:[]}
    proto.linkProgram=function(program) {
      const s=window.__tougeRun
      if(s?.race?.phase==='RUNNING' && !s.paused && !document.querySelector('#launch') && s.run.progress>0){
        const shaders=this.getAttachedShaders(program).map(sh=>this.getShaderSource(sh))
        window.linkData.late.push({progress:s.run.progress,time_ms:s.race.time_ms,shaders})
      }else window.linkData.warm++
      return old.call(this,program)
    }
  })
  await p.goto(base+'?'+q,{waitUntil:'domcontentloaded',timeout:75000})
  await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' && !window.__tougeRun.paused && window.__tougeRun.run.progress>0 && !document.querySelector('#launch'),null,{timeout:65000})
  const start=await p.evaluate(()=>window.__tougeRun.run.progress)
  assert(start > (reverse ? .58 : .2) && start < (reverse ? .64 : .24))
  await p.waitForFunction(limit=>window.__tougeRun?.run?.progress>=limit,reverse ? .74 : .335,{timeout:73000})
  const result=await p.evaluate(()=>({ ...window.linkData,end:window.__tougeRun.run.progress,game:window.__tougeRun.build.built_utc }))
  const rows=[]
  const crypto = require('node:crypto')
  for(const [i,row] of result.late.entries()) {
    const fingerprints = row.shaders.map((s,j)=>{
      const sha=crypto.createHash('sha256').update(s).digest('hex')
      if(process.env.LINK_SOURCES)fs.writeFileSync(path.join(process.env.LINK_SOURCES,sha+'.glsl'),s)
      return sha
    })
    rows.push({progress:row.progress,time_ms:row.time_ms,fingerprints})
    console.log(i,row.progress,row.time_ms,fingerprints.map(x=>x.slice(0,8)))
  }
  const report={engine:browser.version(),query:'?'+q,game:result.game,start,end:result.end,before:result.warm,while_driving:rows,errors}
  fs.writeFileSync(path.join(dir,variant+'.json'),JSON.stringify(report,null,2)+'\n')
  console.log(variant,'linked before GO',result.warm,'during drive',rows.length,start,result.end)
  assert(result.warm>0);assert.deepEqual(errors,[])
  if(expected==='red')assert(rows.length>0)
  else assert.equal(rows.length,0)
 }finally {await browser.close()}
})().catch(error=>{console.error(error);process.exitCode=1})
