// Check actual image decoding, local recovery and touch on the deployed viewer.
const { webkit, chromium, devices } = require('playwright')
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const [base, output, engine] = process.argv.slice(2)
fs.mkdirSync(output, {recursive:true})
const pageUrl = new URL('tokyo.html',base)
async function exercise(name) {
  const wk=name==='webkit'
  const browser=await (wk?webkit.launch({executablePath:process.env.WK}):chromium.launch({channel:'chromium'}))
  const report={engine:name,version:browser.version(),views:[],loaded:[],errors:[]}
  const phone=await browser.newPage({...devices['iPhone 13'],viewport:{width:390,height:844}})
  phone.setDefaultTimeout(30000)
  phone.on('pageerror',e=>report.errors.push(e.message))
  phone.on('response',r=>{
    const file=new URL(r.url()).pathname
    if(r.status()>=400) report.errors.push([file,r.status()])
    if(file.endsWith('.png'))report.loaded.push(file)
  })
  const divider=phone.locator('#divider')
  const ready=()=>phone.waitForFunction(()=>document.querySelector('figure')?.getAttribute('aria-busy')==='false'
    &&[...document.images].every(x=>x.naturalWidth===1584 && x.naturalHeight===732))
  const read=async()=>{
    await ready()
    return phone.evaluate(()=>{
      const f=document.querySelector('figure').getBoundingClientRect()
      return {width:innerWidth,scroll:document.body.scrollWidth,heading:document.querySelector('h1').textContent,
        x:f.x,y:f.y,w:f.width,h:f.height,images:[...document.images].map(x=>x.getAttribute('src')),
        cut:document.querySelector('figure').style.getPropertyValue('--cut'),
        original:document.querySelector('#original').getAttribute('href')}
    })
  }
  const shot=key=>phone.screenshot({path:path.join(output,name+'-'+key+'.png'),scale:'css'})
  const scenes=phone.locator('#list button')
  try {
    await phone.goto(pageUrl.href+'#9020',{waitUntil:'domcontentloaded'})
    const entry=await read()
    assert.match(entry.heading,/野村舊館/)
    assert.equal(await phone.locator('#prior').textContent(),'之前 · R33')
    assert.equal(await phone.locator('#next').textContent(),'之後 · R34')
    assert.equal(new Set(report.loaded).size,2,'the first visit should only need its own scenes')
    assert.equal(await scenes.count(),14)
    for(const [width,height] of [[390,844],[320,568],[568,320],[844,390]]) {
      await phone.setViewportSize({width,height})
      await phone.evaluate(()=>scrollTo(0,0))
      await divider.scrollIntoViewIfNeeded()
      const row=await read()
      assert(row.scroll<=row.width && row.w>=270 && row.x>=0 && row.x+row.w<=width+1)
      assert(Math.abs(row.w/row.h-1584/732)<.01)
      const tapTargets=await phone.locator('nav button,.stepper button').evaluateAll(bs=>bs.map(b=>[b.offsetWidth,b.offsetHeight]))
      assert(tapTargets.every(([w,h])=>w>=44 && h>=44),'before / compare / after need 44px targets')
      const b=await divider.boundingBox()
      await phone.touchscreen.tap(b.x+.75*b.width,b.y+.5*b.height)
      const n=Number(await divider.inputValue())
      assert(n>=65 && n<=88,'divider returned '+n)
      assert.equal((await read()).cut,n+'%')
      await shot(String(width))
      report.views.push({...row,cut:n})
    }
    await phone.locator('#back').tap()
    assert.match((await read()).heading,/汐留/)
    await phone.locator('#forward').tap()
    assert.match((await read()).heading,/野村舊館/)
    await phone.evaluate(()=>location.hash='8844')
    await phone.waitForFunction(()=>document.querySelector('h1').textContent.includes('江戶橋前'))
    assert.match((await read()).heading,/江戶橋/)
    assert.equal(await phone.locator('#next').textContent(),'之後 · G4')
    const photos=new Set()
    for (let i=0;i<14;i++) {
      await scenes.nth(i).tap()
      const row=await read()
      assert.equal(row.original,row.images[0])
      const target=new URL(await phone.locator('#race').getAttribute('href'),pageUrl)
      assert.equal(target.searchParams.get('track'),'TRK-18')
      const wet=(await phone.locator('#station').textContent()).includes('夜雨')
      assert.equal(target.searchParams.get('time'),wet?'night':'day')
      assert.equal(target.searchParams.get('weather'),wet?'rain':'clear')
      assert.equal(await phone.locator('#next').textContent(),i<7?'之後 · R34':'之後 · G4')
      assert.equal(row.cut,'50%')
      for (const file of row.images) photos.add(file)
      for (const value of ['100','0','50']) {
        await phone.locator('[data-position="'+value+'"]').tap()
        assert.equal(await divider.inputValue(),value)
        assert.equal((await read()).cut,value+'%')
      }
    }
    assert.equal(photos.size,28)
    await scenes.nth(5).tap()
    await ready()
    await phone.evaluate(()=>scrollTo(0,0))
    await shot('night')
    if(['localhost','127.0.0.1'].includes(pageUrl.hostname)) {
      // Only in the local fault-injection run. Do not intercept live traffic.
      const other=await browser.newPage({...devices['iPhone 13']})
      await other.route('**/tokyo/*.png', r=>r.abort(), {times:1})
      await other.goto(pageUrl.href)
      await other.waitForFunction(()=>document.querySelector('#note').textContent.includes('載入失敗'))
      await other.locator('#list button').first().tap()
      await other.waitForFunction(()=>[...document.images].every(i=>i.naturalWidth===1584))
      report.retry=true
      await other.close()
    }
    assert.deepEqual(report.errors,[])
    console.log(name,'C1',photos.size,'decoded',report.views.map(v=>v.cut))
  } catch(e) {
    await shot('failed').catch(()=>{})
    throw e
  } finally {
    fs.writeFileSync(path.join(output,name+'.json'),JSON.stringify(report,null,2)+'\n')
    await browser.close()
  }
}
;(async()=>{for (const id of engine?[engine]:['webkit','chromium'])await exercise(id)})()
.catch(e=>{console.error(e);process.exitCode=1})
