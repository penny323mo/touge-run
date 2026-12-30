// iPhone-size WebKit on the delivered page, with no request interception, local overrides or game hooks.
const {webkit,devices}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path')
const [base,out,scene,...keys]=process.argv.slice(2)
const sites=require('./sites.json'), screen={width:844,height:390}
;(async()=>{
 fs.mkdirSync(out,{recursive:true})
 const manifest=JSON.parse(fs.readFileSync(path.join(out,'manifest.json')))
 const engine=await webkit.launch({executablePath:process.env.WK})
 try{
 for(const k of [scene,...keys]){
   const [track,s,hour,weather='clear',extra='']=sites[k]
   const url=base+'?lang=zh&track=TRK-'+track+'&car=gt&s='+s+'&time='+hour+'&weather='+weather+'&ghost=0'+extra+'&v='+manifest.commit.slice(0,8)
   const p=await engine.newPage({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:3})
   try{
    const errors=[],packs=[]
    p.on('pageerror',e=>errors.push(e.message))
    p.on('response',r=>{const u=new URL(r.url());if(r.status()>=400)errors.push([r.status(),u.pathname]);if(u.pathname.endsWith('.pck')) packs.push(u.pathname)})
    p.on('console',r=>{if(/ERROR:|SCRIPT ERROR|shader error|context.?lost|failed to compile/i.test(r.text()))errors.push(r.text().slice(0,206))})
    await p.goto(url,{waitUntil:'domcontentloaded',timeout:90000})
    await p.waitForFunction(()=>{const g=window.__tougeRun;return g?.race?.phase==='RUNNING'&&g.race.time_ms>1000&&!g.paused&&!document.querySelector('#launch')},null,{timeout:140000})
    const report=await p.evaluate(()=>{let g=window.__tougeRun;return {version:g.build.built_utc,track:g.track,car:g.car,pos:g.telemetry.pos,quality:g.quality,time:g.weather.time,race:g.race,dimensions:[document.querySelector('#canvas').width,document.querySelector('#canvas').height]}})
    await p.screenshot({path:path.join(out,k+'.png'),scale:'device'})
    fs.writeFileSync(path.join(out,k+'.json'),JSON.stringify({url,engine:engine.version(),build:manifest.build_sha256,report,packs,errors},null,2)+'\n')
    console.log(k,report.version,report.track,report.pos,report.time,'errors',errors.length)
    assert.equal(report.version,manifest.built_utc);assert.equal(report.track,'TRK-'+track)
    assert.equal(report.car,'gt');assert.equal(report.time,hour);assert.equal(report.race.valid,false)
    assert.deepEqual(report.dimensions,[2532,1170]);assert.deepEqual(errors,[])
    assert(packs.some(n=>n.endsWith('/course_trk15.pck')&&n.includes(manifest.commit.slice(0,8))))
   }finally{await p.close()}
 }
 }finally{await engine.close()}
})().catch(e=>{console.error(e.stack);process.exitCode=1})
