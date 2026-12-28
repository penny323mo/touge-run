const {webkit,devices}=require('playwright'),{execFileSync}=require('node:child_process'),fs=require('node:fs'),path=require('node:path')
const [url,out]=process.argv.slice(2), screen={width:844,height:390}
;(async()=>{
 const b=await webkit.launch({executablePath:process.env.WK})
 const temp=process.env.B+'/drive'
 fs.mkdirSync(temp,{recursive:true})
 try {
  for(const [name,s,time] of [['wtc',1010,'day'],['lisboa',1720,'day'],['hill',2620,'dusk'],['museum',3990,'day'],['dona',4340,'day'],['melco',4520,'day'],['water',5450,'day']]){
   const c=await b.newContext({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:2,recordVideo:{dir:temp,size:screen}})
   const p=await c.newPage()
   const address=url+'?track=TRK-15&car=gt&auto=1&lang=zh&time='+time+'&ghost=0&s='+s
   await p.goto(address,{waitUntil:'domcontentloaded'})
   await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:90000})
   await p.waitForFunction(()=>window.__tougeRun.race.time_ms>10100,null,{timeout:28000})
   const stats=await p.evaluate(()=>[window.__tougeRun.track,window.__tougeRun.race.time_ms,window.__tougeRun.telemetry.speed_kmh])
   const video=p.video()
   await c.close()
   const file=await video.path()
   execFileSync('ffmpeg',['-loglevel','error','-y','-sseof','-9.8','-i',file,'-t','9','-vf','fps=25,format=yuv420p','-an','-c:v','libx264','-crf','17',temp+'/'+name+'.mp4'])
   fs.appendFileSync(temp+'/list.txt',"file '"+name+".mp4'\n")
   console.log(name,address,stats)
  }
  execFileSync('ffmpeg',['-loglevel','error','-y','-f','concat','-safe','1','-i',temp+'/list.txt','-c','copy','-movflags','+faststart',out])
 } finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
