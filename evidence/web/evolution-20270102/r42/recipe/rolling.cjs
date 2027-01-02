// Two untouched, non-ranking mobile runs. Use recorded screenshots to
// register the videos in race time. Do not time performance in this run.
const {chromium,devices}=require('playwright')
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const [a,b,out,previous,next]=process.argv.slice(2)
const screen={width:844,height:390}
const profile=process.env.HARBOUR_PLAN||path.join(__dirname,'locations.json')
const {start,places,track=16}=JSON.parse(fs.readFileSync(profile,'utf8')).mobile
assert((track===16 && [145,400].includes(start)) || (track===15 && start===4530))
const query='?track=TRK-'+track+'&car=gt&time=night&weather=rain&lang=zh&auto=1&ghost=0&s='+start
async function run(site,tag,expected) {
  assert.equal(new URL(site).hostname,'127.0.0.1')
  assert.equal((await (await fetch(site+'BUILD_MANIFEST.json')).json()).commit,expected)
  const browser=await chromium.launch({channel:'chromium'})
  const context=await browser.newContext({...devices['iPhone 13'],screen,viewport:screen,deviceScaleFactor:2,recordVideo:{dir:out,size:screen}})
  const p=await context.newPage()
  const video=p.video(), errors=[], packs=[], samples=[], anchors=[]
  const dest=s=>path.join(out,tag+s)
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|Shader compilation failed|CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,155))})
  p.on('response',r=>{
    const file=path.basename(new URL(r.url()).pathname)
    if(r.status()>=400) errors.push([file,r.status()])
    if(/^course_trk.*\.pck$/.test(file))packs.push([file,r.status()])
  })
  const take=()=>p.evaluate(()=>{
    const r=window.__tougeRun
    return {t:r.race.time_ms,ms:Math.round(performance.now()),place:r.place||{},pos:r.telemetry.pos,
      kmh:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,quality:r.quality,valid:r.race.valid}
  })
  const info={browser:browser.version(),tag,expected,query,screen,errors,packs,samples,anchors}
  try {
    await p.goto(site+query,{timeout:60000})
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:80000})
    info.scene=await p.evaluate(()=>{
      const r=window.__tougeRun
      return [r.build.commit,r.track,r.car,r.reverse,r.weather.time]
    })
    assert.deepEqual(info.scene,[expected,'TRK-'+track,'gt',false,'night'])
    const launched=Date.now()
    while(Date.now()-launched<55000) {
      const c=await take()
      samples.push(c)
      if(c.t>=[1100,17400][anchors.length]) {
        const file='-'+anchors.length+'.png'
        await p.screenshot({path:dest(file),scale:'css'})
        const end=await take()
        anchors.push({file:tag+file,min:c.t,max:end.t})
        if(anchors.length===2)break
      }
      await p.waitForTimeout(110)
    }
    await p.waitForTimeout(800)
    assert.equal(anchors.length,2)
    assert(samples.every(s=>!s.hits&&!s.valid)&&samples.at(-1).kmh>45)
    assert.deepEqual(packs,[['course_trk'+track+'.pck',200]])
    assert.deepEqual(errors,[])
    const directions=[]
    for(const s of samples) {
      const name=s.place.current
      if(name!==directions.at(-1)?.name)directions.push({name,t:s.t,kmh:s.kmh,next:s.place.next})
    }
    info.directions=directions
    console.log(tag,anchors,directions,samples.at(-1).kmh)
    assert.deepEqual(directions.map(d=>d.name),places)
    for(const s of samples) {
      assert(s.place.metres>0 && s.place.metres%10===0)
      assert(s.quality.render_scale===1 && s.quality.msaa===2 && s.quality.fx)
    }
    if(track===15) {
      assert(samples[0].place.metres>=150 && samples[0].place.metres<=170 && samples.at(-1).place.metres<460)
      assert(directions[1].t>directions[0].t)
    } else if(start===400) {
      assert(samples[0].place.metres>=550 && samples.at(-1).place.metres<340)
    } else {
      assert(samples[0].place.metres<=90 && samples.at(-1).place.metres<590)
      assert(directions[1].t>directions[0].t && directions[2].t>directions[1].t)
    }
  } finally {
    fs.writeFileSync(dest('.json'),JSON.stringify(info,null,2)+'\n',{flag:'wx'})
    await context.close()
    await video.saveAs(dest('.webm'))
    await video.delete()
    await browser.close()
  }
}
;(async()=>{
  fs.mkdirSync(out)
  await run(a,'before',previous)
  await run(b,'after',next)
})().catch(e=>{console.error(e);process.exitCode=1})
