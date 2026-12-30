// Ordinary WebKit auto drives, separate from the unrecorded full lap tests.
// Playwright captures the canvas and HUD without system audio.
const {webkit,devices}=require('playwright'),{execFileSync}=require('node:child_process')
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict')
const [url,out]=process.argv.slice(2),screen={width:844,height:390}
const takes=process.env.GUIA_TAKES?JSON.parse(fs.readFileSync(process.env.GUIA_TAKES,'utf8')):[['grid',22,'day','clear'],['corner',1710,'day','clear'],['melco',4380,'day','rain'],['night',1650,'night','rain']]
assert(takes.every(([name])=>/^[a-z][a-z0-9_]*$/.test(name)))
;(async()=>{
 const b=await webkit.launch({executablePath:process.env.WK})
 const temp=fs.mkdtempSync(path.join(process.env.TMPDIR,'guia-drive-'))
 const manifest=await(await fetch(url+'BUILD_MANIFEST.json')).json()
 const log=[]
 try {
  for(const [name,s,time,weather] of takes){
   const c=await b.newContext({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3,recordVideo:{dir:temp,size:screen}})
   const p=await c.newPage(),errors=[]
   const query='?track=TRK-15&car=gt&auto=1&lang=zh&time='+time+'&weather='+weather+'&ghost=0&s='+s
   p.on('pageerror',e=>errors.push(e.message))
   p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
   await p.goto(url+query,{waitUntil:'domcontentloaded'})
   await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:90000})
   await p.waitForFunction(()=>window.__tougeRun.race.time_ms>10600,null,{timeout:45000})
   const stats=await p.evaluate(()=>{const g=window.__tougeRun;return {track:g.track,time:g.race.time_ms,kmh:g.telemetry.speed_kmh,position:g.telemetry.pos,quality:g.quality,build:g.build.built_utc}})
   const video=p.video()
   await c.close()
   const file=await video.path()
   assert.deepEqual(errors,[]);assert.equal(stats.track,'TRK-15');assert.equal(stats.build,manifest.built_utc)
   assert(stats.kmh>5)
   execFileSync('ffmpeg',['-loglevel','error','-sseof','-10.1','-i',file,'-t','9.6','-vf','fps=25,format=yuv420p','-an','-c:v','libx264','-preset','fast','-crf','16',temp+'/'+name+'.mp4'])
   fs.appendFileSync(temp+'/list.txt',"file '"+name+".mp4'\n")
   log.push({name,query,stats,sha:manifest.build_sha256});console.log(name,stats)
  }
  execFileSync('ffmpeg',['-loglevel','error','-f','concat','-safe','1','-i',temp+'/list.txt','-c','copy','-movflags','+faststart',out])
  fs.writeFileSync(out+'.json',JSON.stringify(log,null,2)+'\n')
 } finally{await b.close();fs.rmSync(temp,{recursive:true,force:true})}
})().catch(e=>{console.error(e);process.exitCode=1})
