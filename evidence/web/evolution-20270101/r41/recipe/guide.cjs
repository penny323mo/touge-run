// Real starts in metres on the driving path, in fresh profiles. No overrides.
const {webkit, devices, chromium}=require('playwright')
const fs=require('node:fs')
const path=require('node:path')
const assert=require('node:assert/strict')
const [site,sha,role,out,engine,...keys]=process.argv.slice(2)
assert(['before','after'].includes(role))
assert(new URL(site).hostname==='127.0.0.1'&&site.endsWith('/'))
const routes={
  lisboa:[15,1850,'葡京彎','加思欄'],
  melco:[15,4595,'髮夾彎','漁翁街','night'],
  mandarin:[15,5060,'Mandarin Bend','Outer Harbour','dusk','rev','narrow'],
  approach:[16,194,'梳士巴利道','梳士巴利下通道'],
  entry:[16,242,'梳士巴利下通道','尖東海旁','night'],
  west:[16,2437,'Underpass','Salisbury Rd','day','rev'],
  shore:[16,480,'尖東海旁','科學館道'],
  signage:[16,1255,'Science Museum Rd','Cheong Wan Rd','day','fwd','short'],
  street:[16,1455,'暢運道','漆咸道南','dusk'],
  city:[16,2490,'Nathan Rd','Finish line','night','fwd','wide'],
  twisk:[17,130,'荃灣','光板田'],
  homes:[17,220,'Tsuen Wan','Kwong Pan Tin','day','fwd','compact'],
  tea:[17,4380,'川龍','新開田村'],
  junction:[17,6170,'大帽山道口','荃錦山坳','day','fwd','narrow'],
  summit:[17,6511,'荃錦山坳','英雄亭','dawn'],
  return:[17,4873,'Twisk Crest','Tai Mo Shan Jct','night','rev'],
  pavilion:[17,7360,'英雄亭','大雷石澗','dawn'],
  waterfall:[17,3024,'大雷石澗','英雄亭','day','rev'],
  home:[17,11050,'石崗','終點'],
  tower:[18,8600,'日本橋','江戶橋'],
  elevated:[18,13210,'Hamazakibashi JCT','Finish line','dusk'],
  express:[18,415,'濱崎橋','汐留','night','rev'],
  hills:[18,4230,'霞關','三宅坂','night','fwd','tablet'],
  regular:[1,350,null,null],
}
const sizes={wide:[844,390],short:[568,320],compact:[667,375],narrow:[960,768],tablet:[768,960]}
const desktop={'standard':[1280,720],'compact':[640,480],'square':[560,540],'tall':[720,920]}
const [deskWidth,deskHeight]=desktop[process.env.DESK_SIZE||'standard']
async function trial(browser,key) {
  const [id,m,here,there,time='day',dir='fwd',size='wide']=routes[key]
  const [width,height]=sizes[size]
  const screen={width,height}
  const mobile=engine==='webkit'
  const p=await browser.newPage(mobile?{...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3}:{viewport:{width:deskWidth,height:deskHeight},deviceScaleFactor:1})
  const lang=here&&/^[A-Za-z]/.test(here)?'en':'zh'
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
    if(role==='after'&&here){
      assert.equal(r.place.current,here)
      assert.equal(r.place.next,there)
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
