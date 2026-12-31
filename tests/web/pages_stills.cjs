// Inspect real, unmodified mobile pages after the retirement of the movies.
const { chromium, webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const [root, out, only] = process.argv.slice(2)
const pages = ['lap','drive','guia','mandarin','light','reflections','streets','sunset','pass','compare','hong-kong','garage']
const pairs = { guia:['#fresh','#old'], mandarin:['#fresh','#old'], light:['#new','#old'],
  reflections:['#new','#old'], streets:['#after','#before'], sunset:['#new','#old'], compare:['#b','#a'] }
fs.mkdirSync(out,{recursive:true})

async function run(name) {
  const wk = name === 'webkit'
  const browser = await (wk ? webkit.launch({executablePath:process.env.WK}) : chromium.launch({channel:'chromium'}))
  const report = { engine:name, version:browser.version(), cases:{}, errors:[], movies:[] }
  const p = await browser.newPage({...devices['iPhone 13'],viewport:{width:390,height:844}})
  p.setDefaultTimeout(20000)
  const url = new URL(root)
  let page
  const shot = key => p.screenshot({path:path.join(out,name+'-'+key+'.png'),scale:'css'})
  p.on('request', r => {
    const u = new URL(r.url())
    if (r.resourceType() === 'media' || /\.(mp4|webm|mov)$/i.test(u.pathname)) report.movies.push([page,u.pathname])
  })
  p.on('response', r => {
    if (r.status() >= 400) report.errors.push([page,r.status(),new URL(r.url()).pathname])
  })
  p.on('pageerror', e=>report.errors.push([page,e.message]))
  async function photos(selectors, last='') {
    await p.waitForFunction(([selectors,prev])=>selectors.every(s=>{
      const im=document.querySelector(s)
      return im && im.currentSrc && im.complete && im.naturalWidth && !im.hidden
    }) && document.querySelector(selectors[0]).currentSrc!==prev,[selectors,last])
    await p.evaluate(ss=>Promise.all(ss.map(s=>document.querySelector(s).decode())),selectors)
    const images=await p.evaluate(selectors=>selectors.map(s=>{
      const el=document.querySelector(s)
      return [el.currentSrc,el.naturalWidth,el.naturalHeight]
    }),selectors)
    assert.equal(new Set(images.map(i=>i[0])).size,images.length)
    for (const [src,w,h] of images) {
      assert(src.startsWith(url.href) && w>=390 && h>=150)
      assert.deepEqual([w,h],images[0].slice(1))
    }
    return images
  }
  async function divider() {
    const bar=p.locator('input[type=range]').first()
    await bar.scrollIntoViewIfNeeded()
    await bar.tap({trial:true})
    const box=await bar.boundingBox()
    assert(box && box.width>170)
    if (wk) await p.touchscreen.tap(box.x+.8*box.width,box.y+.5*box.height)
    else {
      const start=Number(await bar.inputValue())/100
      const cd=await p.context().newCDPSession(p)
      const touch=(type,...touchPoints)=>cd.send('Input.dispatchTouchEvent',{type,touchPoints})
      const at=x=>({id:1,x:box.x+x*box.width,y:box.y+box.height*.5})
      await touch('touchStart',at(start))
      for(let i=1;i<=12;i++) await touch('touchMove',at(start+(.8-start)*i/12))
      await touch('touchEnd')
      await cd.detach()
    }
    const n=Number(await bar.inputValue())
    assert(n>66 && n<96, page+' divider at '+n)
    assert(await bar.evaluate((el,value)=>[...document.querySelectorAll('[style]')].some(e=>
      ['--cut','--split'].some(k=>e.style.getPropertyValue(k)===value+'%')),n))
    return n
  }
  try {
    for (page of only ? only.split(',') : pages) {
      assert(pages.includes(page))
      const row = report.cases[page]={}
      await p.goto(new URL(page+'.html',url).href,{waitUntil:'domcontentloaded',timeout:75000})
      await p.waitForFunction(()=>document.body.innerText.trim().length>12)
      row.title=await p.title()
      assert(row.title)
      assert.equal(await p.locator('video, audio, a[href*=".mp4"]').count(),0)
      if(page==='lap') {
        const links=await p.locator('a[href*="TRK-15"]').evaluateAll(nodes=>nodes.map(el=>el.href))
        row.laps=[]
        row.sections=[]
        for(const href of links) {
          const link=new URL(href), q=link.searchParams
          assert.equal(link.origin,url.origin)
          assert.equal(link.pathname,url.pathname)
          assert.equal(q.get('car'),'gt')
          assert(!q.has('auto'))
          if(q.has('s')) {
            const m=Number(q.get('s'))
            assert(m>0 && m<6097.1 && q.get('ghost')==='0')
            row.sections.push(m)
          } else row.laps.push([q.get('time'),q.get('weather')])
        }
        assert.deepEqual(row.laps,[['day','clear'],['dusk','clear'],['night','rain'],['dusk','clear']])
        assert.deepEqual(row.sections,[850,1640,2390,3420,4430,5570,6010])
        await shot(page)
      } else if (page==='drive') {
        const choices=p.locator('#choices button')
        assert.equal(await choices.count(),7)
        row.photos=[]
        let prev=''
        for(let i=0;i<7;i++) {
          await choices.nth(i).tap()
          assert.equal(await choices.nth(i).getAttribute('aria-pressed'),'true')
          const [im]=await photos(['#clip'],prev)
          row.photos.push(im)
          prev=im[0]
        }
        assert.equal(new Set(row.photos.map(im=>im[0])).size,7)
        await shot(page)
      } else if (page==='pass') {
        row.sides=[]
        const buttons=p.locator('button.pick')
        assert.equal(await buttons.count(),4)
        for(let i=0;i<4;i++) {
          await buttons.nth(i).tap()
          for(const side of ['before','after']) {
            await p.locator('#'+side).tap()
            const [im]=await photos(['#still'])
            assert.equal(await p.locator('#'+side).getAttribute('aria-pressed'),'true')
            row.sides.push(im)
          }
        }
        assert.equal(new Set(row.sides.map(im=>im[0])).size,8)
      } else if (pairs[page]) {
        const pair=pairs[page]
        row.first=await photos(pair)
        if(page==='sunset') await p.locator('button.pick').nth(1).tap()
        else await p.locator('#next').tap()
        row.next=await photos(pair,row.first[0][0])
        if(page==='compare') await p.locator('#toggle').tap()
        row.split=await divider()
        if(page==='reflections') {
          await p.locator('#crop').tap()
          await p.locator('#full').tap()
        }
        if(page==='streets') {
          await p.locator('#ground').tap()
          row.ground=await photos(pair,row.next[0][0])
          await p.locator('#driver').tap()
          row.driver=await photos(pair,row.ground[0][0])
        }
      }
      row.overflow=await p.evaluate(()=>document.documentElement.scrollWidth-innerWidth)
      assert(row.overflow<=1,page+' overflow '+row.overflow)
      if (page==='lap'||page==='drive') {
        await p.setViewportSize({width:844,height:390})
        await p.evaluate(()=>scrollTo(0,0))
        await shot(page+'-wide')
        row.wide=await p.evaluate(()=>document.documentElement.scrollWidth-innerWidth)
        assert(row.wide<=1)
        await p.setViewportSize({width:390,height:844})
      }
      assert.deepEqual(report.errors,[])
      assert.deepEqual(report.movies,[])
      console.log(name,page,row.split||'ok')
    }
  } catch(e) {
    await shot('failure-'+page).catch(()=>{})
    throw e
  } finally {
    await browser.close()
    fs.writeFileSync(path.join(out,name+'.json'),JSON.stringify(report,null,2)+'\n')
  }
}
;(async()=>{for(const b of ['webkit','chromium']) await run(b)})().catch(e=>{console.error(e);process.exitCode=1})
