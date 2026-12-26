// Exercise the real, independently packaged album. Standard browser inputs only.
const { devices, webkit, chromium } = require('playwright')
const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert/strict')
const [base, dir, ...selected] = process.argv.slice(2)
const origin = new URL(base)
assert(origin.href === 'https://touge-run-five.vercel.app/' || /^http:\/\/127\.0\.0\.1:\d+\/$/.test(origin.href))
const sizes = {wide:[844,390], tall:[390,844], compact:[568,320], short:[844,290], mini:[320,568], phone:[667,375], desk:[1366,768], tablet:[1024,768]}
async function inspect(browser, engine, key, manifest) {
  const [width,height]=sizes[key], viewport={width,height}
  const mobile=key!=='desk', label=engine+'-'+key
  const ctx=await browser.newContext({...(mobile?devices['iPhone 13']:{}),viewport,screen:viewport,deviceScaleFactor:mobile?3:1})
  const p=await ctx.newPage(), errors=[],requests=[],events=[]
  const press=async selector=>mobile?p.locator(selector).tap():p.locator(selector).click()
  const name=file=>path.join(dir,label+'-'+file)
  const shot=async tag=>p.screenshot({path:name(tag+'.jpg'),scale:'css',quality:94,fullPage:true})
  async function visiblePlayer(label){
    const box=await p.evaluate(()=>{
      const frame=document.querySelector('.screen').getBoundingClientRect()
      const row=document.querySelector('.row').getBoundingClientRect()
      return {top:frame.top,bottom:row.bottom,screen:innerHeight,offset:scrollY}
    })
    assert(box.top>=-1&&box.bottom<=box.screen+1,label+' '+JSON.stringify(box))
    if(label==='picked-ridge'||label==='film'){
      await p.screenshot({path:name(label+'.jpg'),scale:'css',quality:94})
    }
    return box
  }
  p.on('response',r=>{if(r.status()>=400&&!r.url().endsWith('/favicon.ico'))errors.push([r.status(),new URL(r.url()).pathname])})
  p.on('request',r=>{
    const url=new URL(r.url())
    if(!url.protocol.startsWith('http'))return
    if(url.origin!==origin.origin||r.method()!=='GET') errors.push('off-origin/write')
    requests.push(url.pathname.slice(1))
  })
  p.on('pageerror',e=>errors.push(e.message))
  async function verifyFrame(v){
    await p.waitForFunction(expected=>{
      const photo=document.querySelector('#still')
      return !photo.hidden&&photo.complete&&photo.naturalWidth===1688&&photo.currentSrc===document.querySelector('#full').href&&
        !document.querySelector('#badge').hidden&&document.querySelector('#waiting').hidden&&
        document.querySelector(expected).getAttribute('aria-pressed')==='true'
    },v?'#after':'#before',{timeout:30000})
    const s=await p.evaluate(()=>{
      const element=id=>document.querySelector(id),box=id=>element(id).getBoundingClientRect()
      const bad=Array.from(document.querySelectorAll('button,a')).filter(n=>{
        if(n.id==='retry'&&n.hidden)return false
        const r=n.getBoundingClientRect()
        return r.width<43||r.height<43||r.left<-.5||r.right>innerWidth+.5||n.scrollWidth>n.clientWidth+1
      }).map(n=>n.id||n.innerText)
      const hero=box('.screen'),article=box('article')
      return {bad,inner:innerWidth,scroll:document.documentElement.scrollWidth,
        photo:new URL(element('#still').src).pathname.slice(1),url:location.hash,video:new URL(element('#download').href).pathname.slice(1),
        play:new URL(element('#race').href).search,badge:element('#badge').textContent,
        overlap:Math.min(hero.right,article.right)>Math.max(hero.left,article.left)+1&&Math.min(hero.bottom,article.bottom)>Math.max(hero.top,article.top)+1}
    })
    events.push(s)
    assert.equal(s.badge,v?'R12':'R11')
    assert.deepEqual(s.bad,[])
    assert(!s.overlap&&s.scroll<=s.inner+1)
    const params=new URLSearchParams(s.play)
    assert.equal(params.get('traffic'),'1')
    assert.equal(params.get('car'),'gt')
    assert(!params.has('auto')&&!params.has('s')&&!params.has('music'))
    for(const asset of [s.photo,s.video]){
      const f=manifest.files.find(x=>x.path===asset)
      assert(f&&asset.startsWith('passes/'+f.sha256.slice(0,20)+'.'))
    }
    return s
  }
  try{
    const url=new URL('pass.html',base)
    await p.goto(url.href,{waitUntil:'load',timeout:55000})
    await p.waitForFunction(()=>[...document.querySelectorAll('.preview img')].every(i=>i.complete&&i.naturalWidth===636))
    await shot('page')
    for(const scene of ['lamps','wet','dusk','ridge']){
      const initial=await p.evaluate(()=>scrollY)
      await press('[data-scene='+scene+']')
      const newer=await verifyFrame(1)
      newer.viewport=await visiblePlayer('picked-'+scene)
      if(key==='desk')assert.equal(newer.viewport.offset,initial)
      assert.equal(newer.url,'#'+scene)
      await press('#before')
      const old=await verifyFrame(0)
      assert.notEqual(newer.photo,old.photo)
      assert.equal(newer.video,old.video)
      await press('#after')
      if(key==='wide'&&scene==='wet')await shot('wet')
    }
    assert(!requests.some(f=>/\.(mp4|pck|wasm|webm)$/.test(f)))
    assert.equal(new Set(events.map(s=>s.photo)).size,8)
    if(['wide','tall','desk','compact','short'].includes(key)){
      await press('[data-scene=lamps]')
      await press('#play')
      await p.waitForFunction(()=>{const v=document.querySelector('video');return !v.paused&&v.currentTime>.24},null,{timeout:30000})
      const meta=await p.locator('video').evaluate(v=>[v.videoWidth,v.videoHeight,v.duration,v.muted,v.playsInline])
      events.push({meta})
      assert.deepEqual(meta,[1272,588,10,false,true])
      assert.equal(await p.locator('#play').innerText(),'返回相片')
      await visiblePlayer('film')
      await shot('playing')
      if(key==='tall'){
        await p.waitForFunction(()=>document.querySelector('video').currentTime>=5.1,null,{timeout:13000})
        assert.equal(await p.locator('#badge').innerText(),'R12')
        await p.waitForFunction(()=>document.querySelector('video').hidden,null,{timeout:10000})
        await verifyFrame(1)
      }else{
        await press('#after')
        await p.waitForFunction(()=>document.querySelector('video').currentTime>=5.1)
        assert.equal(await p.locator('#badge').innerText(),'R12')
        await press('#before')
        await p.waitForFunction(()=>document.querySelector('video').currentTime<4.9)
        await press('#play')
        assert(await p.locator('video').isHidden())
        await press('#play')
        await press('[data-scene=dusk]')
        await verifyFrame(1)
        assert(await p.locator('video').evaluate(v=>v.paused&&v.hidden&&!v.hasAttribute('src')))
      }
    }
    if(key==='desk'){
      await p.goto(new URL('pass.html#wet',base).href)
      assert.equal((await verifyFrame(1)).url,'#wet')
      await p.locator('#before').focus()
      await p.keyboard.press('Space')
      await verifyFrame(0)
      // Change the hash without a new page, then simulate a dropped movie request locally.
      await p.goto(new URL('pass.html#ridge',base).href)
      await p.waitForFunction(()=>document.querySelector('[data-scene=ridge]').getAttribute('aria-pressed')==='true')
      const ridge=await verifyFrame(1)
      assert.equal(ridge.url,'#ridge')
      if(origin.hostname==='127.0.0.1'){
        const movie=new URL(ridge.video,base).href
        await p.route(movie,route=>route.abort())
        await press('#play')
        await p.locator('#error').waitFor({state:'visible',timeout:15000})
        assert(await p.locator('video').isHidden())
        assert.equal((await verifyFrame(1)).video,ridge.video)
        await shot('fallback')
        await p.unroute(movie)
        await press('#play')
        await p.waitForFunction(()=>!document.querySelector('video').paused&&document.querySelector('video').currentTime>.24)
        assert(await p.locator('#error').isHidden())
        events.push({movieFailure:'photo preserved',retry:'playing'})
        await press('#play')
      }
    }
    if(key==='wide'&&process.env.PASS_RACE==='1'){
      await press('[data-scene=lamps]')
      await press('#race')
      await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:95000})
      await p.waitForFunction(()=>window.__tougeRun.race.time_ms>=1300)
      const g=await p.evaluate(()=>window.__tougeRun)
      assert.deepEqual([g.build.built_utc,g.race.valid,g.track,g.car,g.weather.rain,g.weather.time,g.traffic.on],
        [manifest.built_utc,true,'TRK-04','gt',true,'night',true])
      events.push({started:g.race.phase,valid:g.race.valid,build:g.build.built_utc,target:g.traffic.target})
      await shot('game')
    }
    assert.deepEqual(errors,[])
    console.log('PASS',label,browser.version(),events.length,requests.length)
  }catch(e){
    await shot('issue').catch(()=>{})
    throw e
  }finally{
    fs.writeFileSync(name('trace.json'),JSON.stringify({manifest:manifest.build_sha256,viewport,events,requests,errors},null,2))
    await ctx.close()
  }
}
;(async()=>{
  fs.mkdirSync(dir,{recursive:true})
  const receipt=await (await fetch(new URL('BUILD_MANIFEST.json',base))).json()
  const engine=process.env.PASS_ENGINE||'webkit'
  const b=engine==='webkit'?await webkit.launch():await chromium.launch({channel:'chromium'})
  try{for(const key of selected.length?selected:Object.keys(sizes))await inspect(b,engine,key,receipt)}
  finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
