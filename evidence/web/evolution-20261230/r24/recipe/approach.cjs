// Actual moving gameplay, not the photo camera. Telemetry brackets each
// WebKit exposure. Use positions rather than wall time to compare builds.
const {webkit,devices}=require('playwright'), fs=require('node:fs'), path=require('node:path'),assert=require('node:assert/strict')
const [url,dir,...conditions]=process.argv.slice(2)
const road=JSON.parse(fs.readFileSync('web/guia.json','utf8')).samples
const poses=[1074,1130,1187,1238,1260,1285,1310,1340,1410,1472,1512,1551,1585,1620]
const snap=(station)=>({x:road[station>>1][0],z:road[station>>1][2]})
const lengthAt=([x,y,z])=>{
 let best=Infinity,index=0
 for(let s=500;s<1800;s+=2){const r=snap(s),d=(r.x-x)**2+(r.z-z)**2;if(d<best){best=d;index=s}}
 return index
}
;(async()=>{
 const m=await(await fetch(url+'BUILD_MANIFEST.json')).json()
 const browser=await webkit.launch({executablePath:process.env.WK})
 fs.mkdirSync(dir,{recursive:true})
 try{for(const hour of conditions.length?conditions:['day','dusk','night']){
   const dim={width:844,height:390},errors=[]
   const p=await browser.newPage({...devices['iPhone 13'],screen:dim,viewport:dim,deviceScaleFactor:3})
   p.on('pageerror',e=>errors.push(e.message))
   p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
   p.on('console',e=>{if(/ERROR:|SCRIPT ERROR|context.lost/i.test(e.text()))errors.push(e.text().slice(0,190))})
   const query='?lang=zh&track=TRK-15&car=gt&s=640&time='+hour+'&weather=clear&auto=1&ghost=0&quality=high'
   const sample=()=>p.evaluate(()=>{const g=window.__tougeRun;return {version:g.build.built_utc,phase:g.race.phase,ms:g.race.time_ms,quality:g.quality,car:g.car,pos:g.telemetry.pos,speed:g.telemetry.speed_kmh,hits:g.telemetry.wall_hits,view:g.camera}})
   try{
    await p.goto(url+query,{waitUntil:'domcontentloaded'})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&window.__tougeRun.telemetry.speed_kmh>25&&!document.querySelector('#launch'),null,{timeout:90000})
    for(const station of poses){
      const r=snap(station)
      await p.waitForFunction(x=>window.__tougeRun.telemetry.pos[0]<=x,r.x,{timeout:42000})
      const a=await sample()
      const label=hour+'-'+station
      await p.screenshot({path:path.join(dir,label+'.png'),scale:'device'})
      const b=await sample()
      a.station=lengthAt(a.pos);b.station=lengthAt(b.pos)
      fs.writeFileSync(path.join(dir,label+'.json'),JSON.stringify({a,b,sha:m.build_sha256,engine:browser.version(),query,errors},null,2)+'\n')
      console.log(label,a.station,b.station,a.speed,a.hits)
      assert.equal(a.version,m.built_utc);assert.equal(a.car,'gt');assert.equal(a.hits,0);assert(a.speed>30 && Math.abs(a.station-station)<21);assert.equal(a.phase,'RUNNING');assert.deepEqual(errors,[])
    }
   }finally{await p.close()}
 }}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
