const {webkit,devices}=require('playwright')
const fs=require('node:fs'),assert=require('node:assert/strict')
const [base,target]=process.argv.slice(2)
;(async()=>{
 const browser=await webkit.launch({executablePath:process.env.WK})
 const rows=[]
 try{
   const p=await browser.newPage({...devices['iPhone 13']})
   await p.goto(base+'streets.html?lang=en#night-pj')
   const d=await p.locator('#street-data').evaluate(e=>JSON.parse(e.textContent))
   await p.evaluate(()=>{
     const v=document.querySelector('video')
     window.seq=[]
     window.lastFrame=()=>[performance.now(),v.currentTime,v.seeking,[...document.querySelectorAll('#chapters button')].findIndex(b=>b.getAttribute('aria-current')==='true')]
     for(const e of ['pause','seeked','seeking','playing','timeupdate']){
       v.addEventListener(e,()=>window.seq.push([e,...window.lastFrame()]))
     }
   })
   for(let k=0;k<6;k++)for(let i=0;i<d.movie.chapters.length;i++){
     const at=d.movie.chapters[i].at
     await p.evaluate(()=>window.seq=[])
     await p.locator('#chapters button').nth(i).tap()
     await p.waitForFunction(t=>{
       const v=document.querySelector('video')
       return !v.seeking&&!v.paused&&v.readyState>=2&&v.currentTime>t+.19&&v.currentTime<t+4
     },at,{timeout:45000})
     const immediate=await p.locator('video').evaluate(v=>{v.pause();return window.lastFrame()})
     // A second timeupdate may correct the media time *after* pause.
     await p.waitForTimeout(300)
     await p.waitForFunction(i=>window.lastFrame()[3]===i,i,{timeout:1200}).catch(()=>{})
     const [settled,events]=await p.evaluate(()=>[window.lastFrame(),window.seq])
     rows.push({i,at,immediate,settled,events})
     if (settled[3]!==i) console.error('stale',JSON.stringify(rows.at(-1)))
   }
   console.log(rows.length,'seeks',rows.filter(r=>r.i!==r.immediate[3]).length,'pending at pause',
     rows.filter(r=>r.i!==r.settled[3]).length,'incorrect after settling')
   assert.ok(rows.every(r=>r.settled[3]===r.i))
 }finally{
   fs.writeFileSync(target,JSON.stringify(rows,null,2)+'\n')
   await browser.close()
 }
})().catch(e=>{console.error(e);process.exitCode=1})
