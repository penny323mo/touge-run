// Both engines use the actual player, lossless images and MP4. The release inventory
// separately checks every byte, including the complete movie download.
const fs = require('node:fs')
const {createHash} = require('node:crypto')
const path = require('node:path')
const assert = require('node:assert/strict')
const {webkit, chromium, devices} = require('playwright')
const [site, out] = process.argv.slice(2)
const hosted = new URL(site).protocol === 'https:'
const page = new URL('streets.html', site)
fs.mkdirSync(out, {recursive:true})

async function downloadFilm(p, click) {
  const [download] = await Promise.all([p.waitForEvent('download'),click(p.locator('a.get'))])
  try {
    assert.equal(download.suggestedFilename(),'Touge-Run-Macau-Streets.mp4')
    const sha = createHash('sha256')
    for await (const chunk of await download.createReadStream()) sha.update(chunk)
    return sha.digest('hex')
  } finally {
    await download.delete()
  }
}

async function dragOnPhone(browser) {
  const phone = await browser.newPage({...devices['iPhone 13']})
  try {
    await phone.goto(page.href)
    await phone.waitForFunction(()=>document.querySelector('#status').hidden)
    const cd = await phone.context().newCDPSession(phone)
    const touch = (type,...touchPoints)=>cd.send('Input.dispatchTouchEvent',{type,touchPoints})
    const slider = phone.locator('input[type=range]')
    const f = await slider.boundingBox()
    const point = x=>({x:f.x+f.width*x,y:f.y+f.height*.56,id:1})
    await touch('touchStart',point(Number(await slider.inputValue())/100))
    for (let step=20;step<=80;step+=4) await touch('touchMove',point(step/100))
    await touch('touchEnd')
    assert.equal(await phone.evaluate(()=>window.scrollY),0)
    const value = Number(await slider.inputValue())
    assert(value>75&&value<85)
    await phone.locator('#expand').tap()
    await phone.locator('#zoom').tap()
    const bounds = await phone.locator('#frame').boundingBox()
    const zoomPoint = (x,y=.6)=>({x:bounds.x+bounds.width*x,y:bounds.y+bounds.height*y,id:2})
    await touch('touchStart',zoomPoint(.45))
    await touch('touchMove',zoomPoint(.23,.45))
    await touch('touchEnd')
    const zoomed=await phone.locator('#after').boundingBox()
    assert(zoomed.x<bounds.x-bounds.width*.65&&zoomed.y<bounds.y-bounds.height*.6)
    assert.deepEqual(await phone.locator('#before').boundingBox(),zoomed)
    assert.equal(Number(await slider.inputValue()),value)
    await touch('touchStart',zoomPoint(value/100))
    await touch('touchMove',zoomPoint(.48))
    await touch('touchEnd')
    const second=Number(await slider.inputValue())
    assert(Math.abs(second-48)<3)
    assert.deepEqual(await phone.locator('#after').boundingBox(),zoomed)
    await cd.detach()
    return {normal:value,zoomed:second}
  } finally {
    await phone.close()
  }
}

async function check(kind) {
  const phone = kind === 'webkit'
  const launch = phone ? {executablePath:process.env.WK} : {channel:'chromium'}
  const browser = await (phone ? webkit : chromium).launch({...launch,downloadsPath:process.env.TMPDIR})
  try {
    const options = phone ? {...devices['iPhone 13'], viewport:{width:390,height:844}} : {viewport:{width:1365,height:768}}
    const p = await browser.newPage(options)
    const errors = [], shots = [], jumps = []
    const click = target => phone ? target.tap() : target.click()
    const screen = suffix => p.screenshot({path:path.join(out,kind+'-'+suffix+'.jpg'),scale:'css',quality:91})
    p.on('pageerror', e=>errors.push(e.message))
    p.on('response', r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
    await p.goto(page+'?lang=zh#rotate', {waitUntil:'domcontentloaded'})
    const data = await p.locator('#street-data').evaluate(n=>JSON.parse(n.textContent))
    const {views, angles, movie, builds} = data
    assert.equal(views.length,20)
    assert.equal(angles.length,9)
    const all = [...views,...angles]
    assert.equal(all.length,new Set(all.map(v=>v.key)).size)
    const photos = all.flatMap(v=>v.photos)
    assert.equal(new Set(photos).size,2*all.length)
    assert(photos.every(n=>/^streets\/[0-9a-f]{20}\.webp$/.test(n)))
    assert(all.every(v=>!('mobile' in v)&&v.at>=0&&v.at<movie.duration))
    assert(angles.every(v=>views.some(d=>d.key===v.anchor&&d.query===v.query&&v.at===d.at&&v.hour===d.hour)))
    for(const id of ['day-pj','day-dropoff','night-pj','day-star','night-star','day-waldo','day-wtc','day-land','day-lisboa'])
      assert(angles.some(v=>v.key===id),'Missing street-level view '+id)
    const rev=views.find(v=>v.key==='policeBack')
    assert(rev.reverse&&rev.query.includes('&dir=rev')&&Math.abs(rev.metres-1219)<=1)
    assert(Math.abs(rev.at-views.find(v=>v.key==='police1204').at)<2)
    assert.equal(await p.locator('#driver').getAttribute('aria-pressed'),'true')
    assert.equal(movie.chapters.length, 8)
    // WebKit can return 26.3909999 after pausing at the 26.391 s cue.
    // Check the actual listener on both sides, without seeking or starting audio.
    const markers=await p.locator('video').evaluate((v,chapters)=>{
      const rows=[]
      try {
        for (const {at} of chapters.slice(1)) {
          for (const t of [at-.001, at-.0000001, at, at+.001]) {
            Object.defineProperty(v,'currentTime',{configurable:true,value:t})
            v.dispatchEvent(new Event('timeupdate'))
            rows.push([...document.querySelectorAll('#chapters button')].flatMap((b,i)=>
              b.getAttribute('aria-current')==='true'?[i]:[]))
          }
        }
      } finally {
        delete v.currentTime
        v.dispatchEvent(new Event('timeupdate'))
      }
      return rows
    },movie.chapters)
    assert.deepEqual(markers,movie.chapters.slice(1).flatMap((_,i)=>[[i],[i+1],[i+1],[i+1]]))
    assert.equal(await p.locator('#places option').count(), views.length)
    assert.equal(await p.locator('a.get').getAttribute('href'), 'macau-streets.mp4')
    assert.equal(await p.locator('a.get').getAttribute('download'), 'Touge-Run-Macau-Streets.mp4')
    assert.equal(await p.locator('video').getAttribute('poster'), 'macau-streets.jpg')
    assert.equal(await p.locator('video').getAttribute('src'), 'macau-streets.mp4')
    assert.equal(await p.locator('video').evaluate(v=>v.paused),true)
    assert.equal(await p.locator('a.get').evaluate(b=>b.getBoundingClientRect().bottom<innerHeight), true)
    assert.equal(await p.locator('#links a[href="lap.html"]').count(),1)
    const slider = p.locator('input[type=range]')
    const index = key => views.findIndex(v=>v.key===key)
    async function image(i, en=false, group=views) {
      const v = group[i]
      await p.waitForFunction(key=>document.querySelector('#places').value===key&&document.querySelector('#status').hidden,
                              v.key,{timeout:45000})
      const state = await p.evaluate(()=>{
        const get=id=>document.getElementById(id)
        return {images:['before','after'].map(id=>[get(id).getAttribute('src'),get(id).naturalWidth,get(id).naturalHeight]),
                originals:['left','right'].map(id=>get(id).getAttribute('href')), text:get('title').textContent,
                point:['cx','cy'].map(k=>Number(document.querySelector('.track circle').getAttribute(k))),
                practice:get('sample').getAttribute('href'), fit:document.body.scrollWidth<=innerWidth,
                lang:document.documentElement.lang, hash:location.hash, width:innerWidth,
                ground:get('ground').getAttribute('aria-pressed'), label:get('method').textContent,
                size:get('pixels').textContent, weather:get('weather').textContent,
                keyCount:get('places').options.length,
                aspect:get('frame').clientWidth/get('frame').clientHeight}
      })
      const ground = group===angles
      const [width,height] = ground?[1280,1280]:[2532,1170]
      assert.equal(state.fit,true)
      assert.equal(state.hash,'#'+v.key)
      assert.deepEqual(state.images,v.photos.map(name=>[name,width,height]))
      assert.equal(state.keyCount,group.length)
      assert.equal(state.ground,String(ground))
      assert.equal(state.size,width+' × '+height)
      assert(Math.abs(state.aspect-width/height)<.025)
      assert(state.label.includes(ground?(en?'Off-track':'非行車視角'):'MSAA 2× → 4×'))
      assert.equal(state.weather,v.reverse?(en?'REVERSE':'反向'):v.query.includes('weather=rain')?
        (en?'NIGHT RAIN':'夜雨'):v.hour==='night'?(en?'NIGHT':'夜間'):(en?'DAY':'日間'))
      assert.deepEqual(state.originals,v.photos)
      assert.deepEqual(state.point,v.point)
      assert.equal(state.text,v.name[Number(en)])
      assert.equal(state.lang,en?'en':'zh-Hant-HK')
      assert.equal(state.practice,'./'+(en?v.query.replace('lang=zh','lang=en'):v.query))
      assert(!state.practice.includes('auto='))
      assert(state.images[0][0]!==state.images[1][0])
    }
    async function jump(button, target) {
      await click(button)
      await p.waitForFunction(at=>{
        const v=document.querySelector('video')
        return !v.seeking&&!v.paused&&v.readyState>=2&&v.currentTime>at+.19&&v.currentTime<at+4
      }, target, {timeout:45000})
      const progress=await p.locator('video').evaluate(v=>{
        v.pause()
        return {time:v.currentTime,duration:v.duration,shape:[v.videoWidth,v.videoHeight],error:v.error?.code||null}
      })
      assert.deepEqual(progress.shape,[1920,1080])
      assert(Math.abs(progress.duration-movie.duration)<.2)
      assert.equal(progress.error,null)
      jumps.push([target,progress.time])
    }
    const start = index('rotate')
    await image(start)
    await screen('overview')
    // Live publication checks the complete site's hashes separately.
    // Locally exercise the browser's actual download action on both engines.
    const downloaded = hosted ? null : await downloadFilm(p, click)
    if (!hosted) assert.equal(downloaded,movie.sha)
    const drag = !hosted&&!phone ? await dragOnPhone(browser) : null
    // First click is deliberately a seek while preload="none".
    await jump(p.locator('#jump'),views[start].at)
    await screen('film')
    await click(p.locator('#watch a[href="#compare"]'))
    for (const percent of [100,0,50]) {
      const b=p.locator('[data-cut="'+percent+'"]')
      await click(b)
      assert.equal(await b.getAttribute('aria-pressed'),'true')
      assert.equal(await slider.inputValue(),String(percent))
      assert.equal(await p.locator('.divider').isHidden(),percent!==50)
    }
    const frame=await slider.boundingBox()
    if (phone) {
      await p.touchscreen.tap(frame.x+frame.width*.75,frame.y+frame.height*.5)
    } else {
      await p.mouse.move(frame.x+frame.width*.5,frame.y+frame.height*.5)
      await p.mouse.down()
      await p.mouse.move(frame.x+frame.width*.75,frame.y+frame.height*.5,{steps:12})
      await p.mouse.up()
    }
    const cut = Number(await slider.inputValue())
    assert(cut>=70&&cut<=80,'Divider must respond to input, observed '+cut)
    await slider.focus()
    await p.keyboard.press('ArrowLeft')
    assert.equal(Number(await slider.inputValue()),cut-1)
    assert.equal(await p.locator('#places').inputValue(),'rotate')
    await click(p.locator('#next'))
    await image(start+1)
    if (phone) await click(p.locator('#back'))
    else {
      await p.locator('#next').focus()
      await p.keyboard.press('ArrowLeft')
    }
    await image(start)
    await click(p.locator('[data-cut="0"]'))
    const selected=hosted?[0,index('policeBack'),index('starPodMoon'),index('fork'),views.length-1]:views.map((_,i)=>i)
    for (const i of selected) {
      await p.locator('select').selectOption(views[i].key)
      await image(i)
      shots.push(views[i].key)
    }
    // Switch to the matching street camera, including viewpoint, weather
    // and practice link. This is not a selectable in-race camera.
    const pj=angles.findIndex(v=>v.key==='day-pj')
    await p.locator('select').selectOption('policeBack')
    await image(index('policeBack'))
    await click(p.locator('#ground'))
    await image(pj,false,angles)
    await screen('entrance')
    await click(p.locator('#expand'))
    const modal = p.locator('#viewer')
    assert.equal(await modal.evaluate(d=>d.open),true)
    await image(pj,false,angles)
    await click(p.locator('[data-cut="50"]'))
    await click(p.locator('#zoom'))
    const box=await p.locator('#frame').boundingBox()
    const zoom=await p.locator('#after').boundingBox()
    assert(Math.abs(zoom.width-box.width*2)<1)
    assert.deepEqual(await p.locator('#before').boundingBox(),zoom)
    await p.locator('#zoom').focus()
    await p.keyboard.press('ArrowRight')
    const shifted=await p.locator('#after').boundingBox()
    assert(shifted.x<zoom.x-box.width*.13)
    assert.deepEqual(await p.locator('#before').boundingBox(),shifted)
    assert.equal(await slider.inputValue(),'50')
    await screen('detail')
    await click(p.locator('#zoom'))
    assert.equal(await p.locator('#zoom').getAttribute('aria-pressed'),'false')
    assert.deepEqual(await p.locator('#after').boundingBox(),box)
    await click(p.locator('#nextView'))
    await image(pj+1,false,angles)
    await screen('enlarged')
    await click(p.locator('#prevView'))
    await image(pj,false,angles)
    if (phone) {
      await p.setViewportSize({width:844,height:390})
      await image(pj,false,angles)
      const box=await p.locator('#frame').boundingBox()
      assert(box.height>=270&&box.y>=40&&box.y+box.height<=390)
      await screen('wide-entrance')
      await click(p.locator('#close'))
      await p.setViewportSize({width:390,height:844})
    } else await p.keyboard.press('Escape')
    await p.waitForFunction(()=>document.querySelector('#mount figure')&&!document.querySelector('#viewer').open)
    for (const i of hosted?[pj,angles.findIndex(v=>v.key==='night-star')]:angles.map((_,i)=>i)) {
      await p.locator('select').selectOption(angles[i].key)
      await image(i,false,angles)
      shots.push(angles[i].key)
    }
    await p.goto(page+'?lang=en#night-pj')
    await image(angles.findIndex(v=>v.key==='night-pj'),true,angles)
    await click(p.locator('#driver'))
    await image(index('policeBlue'),true)
    await click(p.locator('#locale'))
    await image(index('policeBlue'))
    await p.locator('select').selectOption(views.at(-1).key)
    await image(views.length-1)
    await click(p.locator('#locale'))
    await image(views.length-1,true)
    await screen('english')
    if (phone) {
      await p.setViewportSize({width:844,height:390})
      await image(views.length-1,true)
      await p.locator('#frame').scrollIntoViewIfNeeded()
      await screen('landscape')
      await p.setViewportSize({width:390,height:844})
      await image(views.length-1,true)
    }
    await click(p.locator('#expand'))
    await image(views.length-1,true)
    await click(p.locator('#close'))
    await p.waitForFunction(()=>document.querySelector('#mount figure'))
    await jump(p.locator('#jump'),views.at(-1).at)
    await jump(p.locator('#watchTop'),0)
    const chapters=p.locator('#chapters button')
    for (const i of hosted?[3,7]:movie.chapters.map((_,i)=>i)) {
      await jump(chapters.nth(i), movie.chapters[i].at)
      assert.equal(await chapters.nth(i).getAttribute('aria-current'),'true')
    }
    await p.locator('video').evaluate(v=>v.play())
    await p.waitForFunction(()=>document.querySelector('video').ended,null,{timeout:30000})
    await screen('finish')
    const ended=await p.locator('video').evaluate(v=>v.ended&&!v.error)
    assert.equal(ended,true)
    assert.deepEqual(errors,[])
    const receipt={kind,version:browser.version(),builds,film:movie.sha,downloaded,shots,jumps,cut,drag,ended,errors}
    fs.writeFileSync(path.join(out,kind+'.json'),JSON.stringify(receipt,null,2)+'\n')
    console.log(kind,shots.length,'pairs,',jumps.length,'seeks, ended',ended)
  } finally {
    await browser.close()
  }
}
;(async()=>{await check('webkit');await check('chromium')})().catch(e=>{console.error(e);process.exitCode=1})
