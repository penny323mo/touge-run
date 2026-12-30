// Fresh website data per sample. Interleave the two local builds in both orders.
// This does not clear WebKit's driver or OS cache. Keep other GPU jobs stopped.
const {webkit,devices}=require('playwright')
const fs=require('node:fs'),assert=require('node:assert/strict')
const [original,revision,file,count='4']=process.argv.slice(2)
const screen={width:844,height:390}
for(const url of [original,revision]) assert.equal(new URL(url).hostname,'127.0.0.1')
const rows=[]
;(async()=>{
  const versions=await Promise.all([original,revision].map(async url=>(await fetch(url+'BUILD_MANIFEST.json')).json()))
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {
    for(let round=0;round<Number(count);round++) {
      for(const wet of round%2?[false,true]:[true,false]) {
        for(const index of round%2?[1,0]:[0,1]){
          const page=await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
          const errors=[]
          page.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
          page.on('pageerror',e=>errors.push(e.message))
          page.on('console',m=>{if(/ERROR:|SCRIPT ERROR|failed to compile|context.lost/i.test(m.text()))errors.push(m.text().slice(0,160))})
          const query='?track=TRK-15&car=gt&auto=1&ghost=0&lang=zh&time='+(wet?'night&weather=rain':'day&weather=clear')
          await page.goto([original,revision][index]+query,{waitUntil:'domcontentloaded',timeout:65000})
          await page.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:90000})
          const sample=await page.evaluate(()=>{
            const r=window.__tougeRun
            return {ms:Math.round(performance.now()), marks:window.__tougeStartup.marks,
                    build:r.build.built_utc,track:r.track,car:r.car,q:r.quality,
                    canvas:[document.querySelector('#canvas').width,document.querySelector('#canvas').height]}
          })
          const warm=sample.marks.warmed-sample.marks.built
          assert.equal(sample.build,versions[index].built_utc)
          assert.equal(sample.track,'TRK-15')
          assert.deepEqual(sample.canvas,[2532,1170])
          assert(sample.q.render_scale===1 && sample.q.msaa===1 && warm>0)
          assert.deepEqual(errors,[])
          rows.push({round,index,wet,query,...sample,warm,errors,engine:browser.version(),sha:versions[index].build_sha256})
          console.log(round,index,wet?'night':'day',sample.ms,warm,sample.marks.warmed)
          fs.writeFileSync(file,JSON.stringify(rows,null,2)+'\n')
          await page.close()
        }
      }
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
