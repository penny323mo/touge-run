// Open real drive buttons on the live WebKit site and two direct race links.
const {webkit,devices}=require('playwright')
const assert=require('node:assert/strict')
const fs=require('node:fs'),path=require('node:path')
const [url,out,...ids]=process.argv.slice(2)
const viewport={width:844,height:390}
const expected=JSON.parse(fs.readFileSync(path.join(out,'../manifest.json')))
async function open(browser,id){
 const p=await browser.newPage({...devices['iPhone 13'],screen:viewport,viewport,deviceScaleFactor:3})
 const errors=[],packs=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.on('response',r=>{
  const f=new URL(r.url()).pathname.split('/').pop()
  if(r.status()>=400)errors.push([f,r.status()])
  if(/\.pck$/.test(f)) packs.push([f,r.status()])
 })
 p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/.test(m.text()))errors.push(m.text().slice(0,160))})
 try{
  const [car,src]=id.split('-')
  const track=src==='tokyo'?'TRK-18':'TRK-15'
  if(src==='panel'){
   await p.goto(url+'garage.html#'+car,{timeout:90000})
   assert.equal(await p.locator('[data-car][aria-pressed=true]').getAttribute('data-car'),car)
   await p.locator('#pit-car').evaluate(i=>i.decode())
   await p.locator('#test-drive').tap()
   await p.waitForURL(/track=TRK-15/,{timeout:60000})
  }else{
   await p.goto(url+'?lang=zh&track='+track+'&car='+car+'&time=day&weather=clear&v='+expected.commit.slice(0,7),{waitUntil:'domcontentloaded',timeout:90000})
  }
  await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:125000})
  await p.keyboard.down('ArrowUp')
  await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>45,null,{timeout:30000})
  await p.keyboard.up('ArrowUp')
  const sample=await p.evaluate(()=>{
    const s=window.__tougeRun
    return {track:s.track,car:s.car,game:s.build.built_utc,valid:s.race.valid,speed:s.telemetry.speed_kmh,
      hits:s.telemetry.wall_hits,quality:s.quality,marks:window.__tougeStartup.marks}
  })
  await p.screenshot({path:path.join(out,id+'.png'),scale:'css'})
  fs.writeFileSync(path.join(out,id+'.json'),JSON.stringify({id,engine:browser.version(),viewport,hash:expected.build_sha256,sample,packs,errors},null,2)+'\n')
  assert.equal(sample.game,expected.built_utc)
  assert.equal(sample.track,track)
  assert.equal(sample.car,car)
  assert(sample.valid&&sample.speed>40&&sample.hits===0)
  assert.deepEqual(packs.filter(([n])=>/^car_/.test(n)),[['car_'+car+'.pck',200]])
  assert.deepEqual(packs.filter(([n])=>/^course_/.test(n)),[['course_'+track.replace('-','').toLowerCase()+'.pck',200]])
  assert.deepEqual(errors,[])
  console.log(id,sample.game,sample.car,sample.track,sample.speed)
 }finally{await p.close()}
}
;(async()=>{
 fs.mkdirSync(out,{recursive:true})
 const browser=await webkit.launch({executablePath:process.env.WK})
 try{for(const id of ids)await open(browser,id)}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
