const {webkit,devices,chromium}=require('playwright'),fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const [url,folder,...scenes]=process.argv.slice(2)
const cases={...JSON.parse(fs.readFileSync(process.env.GUIA_SITES || require.resolve('./sites.json'),'utf8')),forest:['01',255,'day'],street:['04',95,'day'],night:['04',215,'night','rain'],ridge:['01',567,'dusk'],ice:['14',104,'day'],low:['01',255,'day','clear','&quality=low'],grid:['01',22,'day']}
;(async()=>{
 const m=await(await fetch(url+'BUILD_MANIFEST.json')).json()
 const browser=await (process.env.CHROME?chromium.launch({channel:'chromium'}):webkit.launch({executablePath:process.env.WK}))
 fs.mkdirSync(folder,{recursive:true})
 try {
 for(const scene of scenes){
  const [track,s,t,weather='clear',extra='',car='gt']=cases[scene]
  const query='?lang=zh&track=TRK-'+track+'&car='+car+'&s='+s+'&time='+t+'&weather='+weather+'&ghost=0'+extra
  const dims={width:844,height:390}
  const p=await browser.newPage({...devices['iPhone 13'],screen:dims,viewport:dims,deviceScaleFactor:3})
  const errors=[],notes=[]
  p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',e=>{
   if(/ERROR:|SCRIPT ERROR|failed to compile|context.lost|incomplete.framebuffer/i.test(e.text()))errors.push(e.text().slice(0,220))
   if(/MSAA|multisample|overrides|antialias|fallback|unsupported/i.test(e.text()))notes.push(e.text().slice(0,180))
  })
  await p.addInitScript(()=>{
   const g=WebGL2RenderingContext.prototype
   const sizes={},samples=[],orig=g.renderbufferStorageMultisample,call=g.viewport
   g.viewport=function(x,y,w,h){let k=w+'x'+h;sizes[k]=(sizes[k]||0)+1;return call.apply(this,arguments)}
   g.renderbufferStorageMultisample=function(target,n,format,w,h){const v=orig.apply(this,arguments)
    samples.push({w,h,request:n,actual:this.getRenderbufferParameter(target,this.RENDERBUFFER_SAMPLES),format})
    return v}
   window.observeEdges={samples,sizes}
  })
  try{
   await p.goto(url+query,{waitUntil:'domcontentloaded',timeout:80000})
   await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!window.__tougeRun.paused&&!document.querySelector('#launch'),null,{timeout:90000})
   await p.waitForFunction(()=>window.__tougeRun?.race.time_ms>1250,null,{timeout:10000})
   const sample=()=>p.evaluate(()=>{const v=window.__tougeRun;return {q:v.quality,build:v.build.built_utc,track:v.track,car:v.car,speed:v.telemetry.speed_kmh,transparency:v.touch.transparency,pos:v.telemetry.pos,ms:v.race.time_ms,canvas:[document.querySelector('#canvas').width,document.querySelector('#canvas').height],gl:window.observeEdges}})
   const a=await sample()
   if(!/^[br]\d/.test(scene))await p.screenshot({path:path.join(folder,scene+'.png'),scale:'device'})
   await p.screenshot({path:path.join(folder,scene+'-phone.png'),scale:'css'})
   const b=await sample()
   const row={a,b,query,engine:browser.version(),sha:m.build_sha256,errors,notes}
   fs.writeFileSync(path.join(folder,scene+'.json'),JSON.stringify(row,null,2))
   console.log(scene,a.ms,a.speed,a.q.render_scale,a.q.msaa,a.gl.sizes,JSON.stringify(a.gl.samples.slice(-2)),notes.slice(0,2))
   assert.equal(a.build,m.built_utc);assert.equal(a.car,car);assert.equal(a.track,'TRK-'+track);assert.deepEqual(a.q,b.q);assert.deepEqual(a.canvas,[2532,1170]);assert.deepEqual(errors,[])
  } finally {await p.close()}
 }
 } finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
