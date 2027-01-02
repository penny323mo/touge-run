// Real starts in metres on the driving path, in fresh profiles. No overrides.
const {webkit, devices, chromium}=require('playwright')
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const [site,sha,role,out,engine,...keys]=process.argv.slice(2)
assert(['before','after'].includes(role))
assert(new URL(site).hostname==='127.0.0.1'&&site.endsWith('/'))
const profile=process.env.HARBOUR_PLAN||path.join(__dirname,'locations.json')
const routes=JSON.parse(fs.readFileSync(profile,'utf8')).views
const sizes={wide:[844,390],short:[568,320],compact:[667,375],narrow:[960,768],tablet:[768,960]}
const desktop={'standard':[1280,720],'compact':[640,480],'square':[560,540],'tall':[720,920]}
const [deskWidth,deskHeight]=desktop[process.env.DESK_SIZE||'standard']
async function trial(browser,key) {
  const [id,m,here,there,time='day',dir='fwd',size='wide']=routes[key]
  const [width,height]=sizes[size]
  const screen={width,height}
  const mobile=engine==='webkit'
  const p=await browser.newPage(mobile?{...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3}:{viewport:{width:deskWidth,height:deskHeight},deviceScaleFactor:1})
  const lang=key==='start'||key==='opposite'?'en':'zh'
  const cn={'Salisbury Rd':'梳士巴利道','Underpass':'梳士巴利下通道',
    'TST East Seafront':'尖東海旁','Science Museum Rd':'科學館道',
    'Dona Maria Bend':'海角遊雲','Melco Hairpin':'髮夾彎',"Fisherman's St":'漁翁街',
    'Guia Esses':'松山連彎',"Fisherman's Bend":'漁翁彎'}
  const track='TRK-'+String(id).padStart(2,'0')
  const query='?track='+track+'&car=gt&ghost=0&lang='+lang+'&time='+time+'&weather='+(time==='night'?'rain':'clear')+'&s='+m+(dir==='rev'?'&dir=rev':'')
  const errors=[],packs=[]
  const result={key,role,query,engine,version:browser.version(),viewport:p.viewportSize(),errors,packs}
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',e=>{if(/SCRIPT ERROR|ERROR:|Shader compilation failed|CONTEXT_LOST/i.test(e.text()))errors.push(e.text().slice(0,180))})
  p.on('response',r=>{
    const file=path.basename(new URL(r.url()).pathname)
    if(/^course_trk.*pck$/.test(file))packs.push([file,r.status()])
    if(r.status()>=400)errors.push([file,r.status()])
  })
  try {
    await p.goto(site+query,{timeout:60000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' && window.__tougeRun?.race?.time_ms>=1150,null,{timeout:70000})
    result.frame=await p.evaluate(()=>{
      const r=window.__tougeRun
      const canvas=document.querySelector('canvas')
      return {track:r.track,car:r.car,reverse:r.reverse,revision:r.build.commit,telemetry:r.telemetry,quality:r.quality,race:r.race,place:r.place||{},cue:r.coach.cue,line:r.coach.line,weather:r.weather,size:[canvas.width,canvas.height]}
    })
    await p.screenshot({path:path.join(out,key+'.png'),scale:'css'})
    const r=result.frame
    console.log(key,r.track,r.telemetry.pos.join('/'),r.telemetry.speed_kmh,JSON.stringify(r.place))
    assert.equal(r.revision,sha)
    assert.equal(r.reverse,dir==='rev')
    assert.equal(r.track,track)
    assert.equal(r.car,'gt')
    assert.equal(r.race.valid,false)
    assert(r.telemetry.wall_hits===0 && r.telemetry.speed_kmh<1)
    if(id>=15)assert.deepEqual(packs,[['course_trk'+id+'.pck',200]])
    assert.deepEqual(errors,[])
    if(here){
      assert.equal(r.place.current,lang==='zh'?cn[here]:here)
      assert.equal(r.place.next,lang==='zh'?cn[there]:there)
      assert(r.place.metres>0 && r.place.metres%10===0)
      const d=r.place.target_m-m
      assert(Math.abs(r.place.metres-d)<12 && d>0)
    }else assert.deepEqual(r.place,{})
  }catch(e){
    result.failure=e.message.split('Call log')[0].slice(0,300)
    throw e
  }finally{
    fs.writeFileSync(path.join(out,key+'.json'),JSON.stringify(result,null,2)+'\n',{flag:'wx'})
    await p.close()
  }
}
;(async()=>{
  assert(['webkit','chromium'].includes(engine))
  fs.mkdirSync(out,{recursive:true})
  const browser=engine==='webkit'?await webkit.launch({executablePath:process.env.WK}):await chromium.launch({channel:'chromium'})
  try{for(const key of keys.length?keys:Object.keys(routes))await trial(browser,key)}
  finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
