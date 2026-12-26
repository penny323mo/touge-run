// Touch, keyboard and media checks for the public before/after reader.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs'), path = require('node:path')
const [base, dir, ...run] = process.argv.slice(2)
const root = new URL(base)
assert((root.hostname === '127.0.0.1' && root.protocol === 'http:') ||
  root.href === 'https://touge-run-five.vercel.app/')
const layouts = { wide:[844,390], desk:[1350,820], tall:[390,844], narrow:[320,568], small:[568,320], tablet:[1024,768] }
const file = name => path.join(dir,name)
async function layout(browser, name, receipt) {
  const [width,height] = layouts[name]
  const viewport = {width,height}
  const p = await browser.newPage(name==='desk'?{viewport}:{...devices['iPhone 13'], viewport,screen:viewport,deviceScaleFactor:3})
  const errors=[], requests=[], frames=[]
  const shot = label => p.screenshot({path:file(name+'-'+label+'.jpg'),scale:'css',quality:96})
  const check = async sel => {
    const boxes=await p.locator(sel).evaluateAll(nodes=>nodes.map(n=>{
      const r=n.getBoundingClientRect()
      return [n.id||n.dataset.scene||n.innerText.slice(0,12),r.left,r.right,r.height,n.scrollWidth-n.clientWidth]
    }))
    assert(boxes.length>0)
    for(const b of boxes) assert(b[1]>=-1 && b[2]<=width+1 && b[3]>=33 && b[4]<=2, JSON.stringify(b))
  }
  const press = async selector => name==='desk'?p.locator(selector).click():p.locator(selector).tap()
  p.on('pageerror',e=>errors.push(e.message))
  p.on('response',r=>{if(r.status()>=400) errors.push([r.status(),new URL(r.url()).pathname])})
  p.on('request',r=>{
    const u=new URL(r.url())
    if(u.protocol.startsWith('http')){
      requests.push(u.pathname)
      if(u.origin!==root.origin||r.method()!=='GET')errors.push(['off-site or write',u.pathname])
    }
  })
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,218))})
  async function verifyPair(i) {
    await p.waitForFunction(n=>document.querySelectorAll('.pick')[n]?.getAttribute('aria-current')==='true'
      && document.querySelector('#busy')?.hidden && ['old','new'].every(id=>{
        const el=document.getElementById(id)
        return el.complete && el.naturalWidth===844 && el.naturalHeight===390
      }),i,{timeout:25000})
    const state=await p.evaluate(()=>{
      const urls=['old','new','original','current'].map(id=>{
        const e=document.getElementById(id)
        return new URL(e.src||e.href).pathname.slice(1)
      })
      return {urls,label:document.querySelector('#legend').innerText,cut:document.querySelector('#split').value}
    })
    const [a,b,c,d]=state.urls
    assert(a!==b && a===c && b===d && state.cut==='31' && state.label)
    for(const f of [a,b]){
      const entry=receipt.files.find(it=>it.path===f)
      assert(entry && f==='sunset/'+entry.sha256.slice(0,20)+'.jpg')
    }
    frames.push(state)
  }
  try{
    await p.goto(new URL('sunset.html',root).href,{waitUntil:'domcontentloaded',timeout:60000})
    await verifyPair(0)
    // An unopened scene must not take a connection from the visible comparison.
    const first = [...new Set(requests.filter(url=>url.endsWith('.jpg')))].slice(0,2)
    assert.deepEqual(first.sort(),frames[0].urls.slice(0,2).map(f=>'/'+f).sort())
    assert.equal(await p.locator('.pick').count(),6)
    assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),true)
    await check('#toggle,#race,.pick,.rail button,#motion')
    await shot('open')
    assert(!requests.some(x=>/\.mp4|\.pck|\.wasm|^\/views\//.test(x)))
    const range=p.locator('#split')
    const rect=await range.boundingBox()
    await p.mouse.move(rect.x+rect.width*.31,rect.y+rect.height*.5)
    await p.mouse.down()
    await p.mouse.move(rect.x+rect.width*.76,rect.y+rect.height*.5,{steps:6})
    await p.mouse.up()
    assert(Math.abs(Number(await range.inputValue())-76)<4,'slider')
    await press('#after')
    assert.equal(await range.inputValue(),'0')
    await press('#before')
    assert.equal(await range.inputValue(),'100')
    await press('#both')
    assert.equal(await range.inputValue(),'50')
    if(name==='desk'){
      await range.focus()
      await p.keyboard.press('ArrowRight')
      assert.equal(await range.inputValue(),'51')
    }
    if(['wide','tall','desk'].includes(name)){
      for(let i=1;i<6;i++) {
        await press('.pick:nth-child('+(i+1)+')')
        await verifyPair(i)
      }
      assert.equal(new Set(frames.flatMap(f=>f.urls)).size,12)
      await p.evaluate(()=>scrollTo(0,0))
      await shot('traffic')
      await press('#toggle')
      await p.waitForFunction(()=>document.getElementById('movie').currentTime>0.3,null,{timeout:25000})
      const film=await p.locator('video').evaluate(v=>{
        v.currentTime=v.duration*.72
        return {duration:v.duration,width:v.videoWidth,height:v.videoHeight}
      })
      assert(film.duration>=12 && film.width===844 && film.height===390)
      await p.waitForFunction(()=>{const v=document.querySelector('video');return !v.seeking&&v.currentTime/v.duration>.7&&v.readyState>=2})
      await shot('movie')
      await press('#toggle')
      await verifyPair(5)
      assert(await p.locator('video').evaluate(v=>v.paused&&v.hidden))
    }
    assert.deepEqual(errors,[])
    const paired=await p.locator('#motion').getAttribute('href')
    const entry=receipt.files.find(f=>f.path===paired)
    assert(entry && entry.bytes<=5*1024**2 && paired==='sunset/'+entry.sha256.slice(0,20)+'.mp4')
    if(name==='tall'||name==='desk'){
      const [preview]=await Promise.all([p.context().waitForEvent('page',{timeout:15000}),press('#motion')])
      try{
        await preview.waitForFunction(()=>document.querySelector('video')?.readyState>=1,null,{timeout:25000})
        const info=await preview.locator('video').evaluate(v=>[v.videoWidth,v.videoHeight,v.duration])
        assert.deepEqual(info,[844,780,10])
        assert.equal(new URL(preview.url()).pathname,'/'+paired)
        frames.push({paired,info})
      }finally{ await preview.close() }
    }
    if(name==='wide'){
      await press('#race')
      await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING'&&!document.querySelector('#launch'),null,{timeout:90000})
      const go=await p.evaluate(()=>{
        const s=window.__tougeRun
        return [s.build.built_utc,s.track,s.car,s.weather.time,s.traffic.cars,s.race.valid]
      })
      assert.deepEqual(go.slice(0,5),[receipt.built_utc,'TRK-01','gt','dusk',9])
      assert.equal(go[5],true)
      assert(!new URL(p.url()).searchParams.has('auto'))
      frames.push({go})
      await p.keyboard.down('ArrowUp')
      await p.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>45,null,{timeout:10000})
      await shot('play')
      await p.keyboard.up('ArrowUp')
    }
    assert.deepEqual(errors,[])
    console.log(name,'PASS',frames.length)
  } catch(e){
    await shot('failure').catch(()=>{})
    throw e
  } finally{
    fs.writeFileSync(file(name+'.json'),JSON.stringify({version:receipt.build_sha256,layout:viewport,requests,frames,errors},null,2))
    await p.context().close()
  }
}
;(async()=>{
  fs.mkdirSync(dir,{recursive:true})
  const receipt=await (await fetch(new URL('BUILD_MANIFEST.json',root))).json()
  const browser=await webkit.launch()
  try{
    for(const name of run.length?run:Object.keys(layouts)) await layout(browser,name,receipt)
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
