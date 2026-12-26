// Run against an isolated export. Do not send player saves to a public origin.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert/strict')
const [base, dir, ...which] = process.argv.slice(2)
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
const modes = { zh: [844,390], en:[667,320], portrait:[390,844], compact:[568,320], late:[844,390], run:[844,390] }

async function exercise(browser, name) {
  const [width,height] = modes[name]
  const viewport = {width,height}, lang = ['en','late','compact'].includes(name) ? 'en' : 'zh'
  const options = {...devices['iPhone 13'], viewport, screen:viewport, deviceScaleFactor:3}
  if (name === 'run') options.recordVideo = {dir:path.join(process.env.TMPDIR,'output'),size:viewport}
  const ctx = await browser.newContext(options)
  const p = await ctx.newPage(), errors = [], frames = []
  const file = key => path.join(dir,name+'-'+key)
  p.on('console',m=>{ if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0,230)) })
  p.on('pageerror',e=>errors.push(e.message))
  const shot = key => p.screenshot({path:file(key+'.jpg'),quality:98,scale:'css'})
  async function capture(key){
    const sample = await p.evaluate(()=> {
      const s=window.__tougeRun
      return {build:s.build.built_utc,time:s.race.time_ms,track:s.track,car:s.car,traffic:s.traffic,
        weather:s.weather,kmh:s.telemetry.speed_kmh,pos:s.telemetry.pos,quality:s.quality,phase:s.race.phase}
    })
    frames.push(sample)
    await shot(key)
    return sample
  }
  try {
    const extra = name === 'run' ? '&track=TRK-01&car=gt&time=dusk&traffic=1&auto=1&ghost=0' : ''
    await p.goto(base+'?lang='+lang+extra,{waitUntil:'domcontentloaded',timeout:45000})
    if (name !== 'run') {
      const button=p.locator('[data-launch=sunset]')
      if(name==='late') {
        await p.waitForSelector('#launch.ready',{timeout:35000})
        await p.waitForTimeout(880)
      }
      await p.waitForFunction(()=>[...document.querySelectorAll('#launch [data-launch]')].length===6)
      const rects=await p.locator('#launch [data-launch]').evaluateAll(bs=>bs.map(b=>{
        const {x,y,width,height}=b.getBoundingClientRect()
        return {button:b.dataset.launch,x,y,width,height,front:document.elementFromPoint(x+width/2,y+height/2)===b,clip:b.scrollWidth>b.clientWidth+1}
      }))
      fs.writeFileSync(file('controls.json'),JSON.stringify(rects,null,2))
      await shot('home')
      assert.equal((await button.textContent()).trim(),lang==='en'?'SUNSET TRAFFIC':'日落車流')
      for (const r of rects) {
        assert(r.front && !r.clip && r.y>=-1 && r.x>=-1 && r.y+r.height<=height+1 && r.x+r.width<=width+1,JSON.stringify(r))
        for(const other of rects) {
          if(r===other) continue
          assert(r.x+r.width<=other.x+1 || other.x+other.width<=r.x+1 || r.y+r.height<=other.y+1 || other.y+other.height<=r.y+1,'overlap '+r.button+' '+other.button)
        }
      }
      if (['portrait','compact'].includes(name)) { assert.deepEqual(errors,[]); return }
      await button.tap()
    }
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!window.__tougeRun.paused&&!document.querySelector('#launch'),null,{timeout:40000})
    const x=await capture('go')
    assert.equal(x.track,'TRK-01')
    assert.equal(x.car,'gt')
    assert(!x.weather.rain && x.traffic.on && x.traffic.cars>0)
    assert.equal(x.weather.time,'dusk')
    if (name !== 'run') {
      await p.keyboard.down('ArrowUp')
      await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>46,null,{timeout:10000})
      await capture('moving')
      await p.keyboard.up('ArrowUp')
    } else {
      let last='0/0'
      while(true) {
        await p.waitForFunction((prior)=>{
          const s=window.__tougeRun
          return s.race.phase==='FINISHED'||s.traffic.overtakes+'/'+s.traffic.hits!==prior
        },last,{timeout:125000})
        const ev=await capture('event'+frames.length)
        console.log('traffic',ev.time,ev.traffic.overtakes,ev.traffic.hits,ev.traffic.close,ev.traffic.chain,ev.traffic.gap_m)
        if(ev.phase==='FINISHED') break
        last=ev.traffic.overtakes+'/'+ev.traffic.hits
        if(ev.traffic.gap_m>0){
          assert(ev.traffic.gap_m>=.35&&ev.traffic.gap_m<=1.25)
          await p.waitForTimeout(260)
          await capture('clear'+ev.traffic.close)
        }
      }
      await p.waitForTimeout(2700)
      const end = await capture('results')
      assert(end.traffic.close>0 && end.traffic.close<=end.traffic.overtakes && end.traffic.best<=end.traffic.close)
      assert.equal(end.traffic.overtakes,frames.at(-2).traffic.overtakes)
    }
    assert.deepEqual(errors,[])
  } catch (e) {
    await shot('failure').catch(()=>{})
    throw e
  } finally {
    fs.writeFileSync(file('run.json'),JSON.stringify({frames,errors},null,2))
    await ctx.close()
    if (p.video()) await p.video().saveAs(file('traffic.webm'))
  }
}
;(async()=>{
  fs.mkdirSync(dir,{recursive:true})
  const browser=await webkit.launch()
  try{
    for(const name of which.length?which:Object.keys(modes)){
      await exercise(browser,name)
      console.log(name,'OK')
    }
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
