// Exercise the packaged comparison over HTTP under the same subpath as Pages.
// These are ordinary WebKit loads. No response rewriting, injected game state
// or local storage from the player's browser is involved.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs'), path = require('node:path')
const [site, evidence] = process.argv.slice(2)
const chapter = process.env.GUIA_GALLERY || 'guia'
assert(['guia','mandarin'].includes(chapter))
const hotels = chapter === 'mandarin'
const first = hotels ? '#sunset' : '#turn', last = hotels ? '#lookingBack' : '#rev'
const pageName = site+chapter+'.html'
const chapters = hotels ? ['日間直路','駛過酒店','日落入彎','雨夜行車'] : ['日間起步','葡京彎','雨中髮夾','夜雨剎車']
const root = new URL(site)
assert(root.pathname.endsWith('/'))
fs.mkdirSync(evidence, { recursive: true })

async function inspect(browser, width, height, device) {
  const size = { width, height }
  const page = await browser.newPage({
    ...(device ? devices['iPhone 13'] : {}),
    viewport: size, screen: size, deviceScaleFactor: device ? 3 : 1
  })
  const issues = [], media = new Set(), views = []
  page.on('pageerror', e => issues.push(e.message))
  page.on('response', r => {
    const u = new URL(r.url())
    // WebKit exposes decoded local media fragments as same-origin blob URLs.
    const localMedia = u.protocol === 'blob:' && u.origin === root.origin
    if (r.status() >= 400 || (!localMedia && !u.href.startsWith(root.href))) issues.push([r.status(),u.href])
    if (u.pathname.endsWith('.mp4')) media.add(u.pathname)
  })
  const click = async locator => device ? locator.tap() : locator.click()
  const loaded = async () => {
    await page.locator('#status').waitFor({ state: 'hidden', timeout: 60000 })
    const info = await page.evaluate(() => {
      const get = s => document.querySelector(s)
      const rect = get('#frame').getBoundingClientRect()
      return {
        key: location.hash,
        w: document.documentElement.scrollWidth,
        box: [rect.left,rect.right,rect.width/rect.height],
        title: get('#name').textContent,
        selected: get('nav [aria-current="true"]')?.textContent,
        images: [...get('#frame').querySelectorAll('img')].map(e => [e.naturalWidth,e.naturalHeight,e.currentSrc]),
        originals: ['#originalB','#originalA'].map(s => get(s).href),
        target: get('#sample').href, race: get('.race').href
      }
    })
    assert(info.w <= width, 'horizontal overflow at '+width)
    assert(info.box[0] >= -.1 && info.box[1] <= width+.1 && Math.abs(info.box[2]-844/390)<.015, JSON.stringify(info.box))
    assert.deepEqual(info.images.map(a=>a.slice(0,2)), [[2532,1170],[2532,1170]])
    assert.deepEqual(info.images.map(a=>a[2]),info.originals)
    assert.notEqual(info.originals[0], info.originals[1])
    assert.equal(info.title,info.selected)
    assert(info.target.startsWith(site+'?lang=zh&track=TRK-15&car=gt&s='))
    assert(info.race.startsWith(site+'?lang=zh&track=TRK-15&car=gt'))
    return info
  }
  const snap = name => page.screenshot({path:path.join(evidence,name+'-'+width+'.png'),scale:'css', fullPage:width<=390})
  try {
    await page.goto(pageName+first,{waitUntil:'domcontentloaded'})
    views.push(await loaded())
    assert.equal(views[0].key, first)
    assert.equal(await page.locator('#originalB').textContent(), hotels ? 'R23 原圖 ↗' : 'R22 原圖 ↗')
    if(hotels) assert.equal(await page.locator('a[href="guia.html"]').count(),1)
    await snap('viewer')
    const slider=page.getByRole('slider')
    for (const n of ['100','0','50']) {
      await click(page.locator('[data-view="'+n+'"]'))
      assert.equal(await slider.inputValue(),n)
      assert.equal(await page.locator('.line').isHidden(), n !== '50')
    }
    await slider.press('ArrowRight')
    assert.equal(await slider.inputValue(),'51')
    await slider.scrollIntoViewIfNeeded()
    const box = await slider.boundingBox()
    if(device) {
      await page.touchscreen.tap(box.x+box.width*.25,box.y+box.height*.5)
      assert(Math.abs(Number(await slider.inputValue())-25)<5, 'tap a quarter of the photograph')
      await click(page.locator('[data-view="50"]'))
      await slider.scrollIntoViewIfNeeded()
    }
    await page.mouse.move(box.x+box.width*.51,box.y+box.height*.5)
    await page.mouse.down()
    await page.mouse.move(box.x+box.width*.72,box.y+box.height*.5,{steps:4})
    await page.mouse.up()
    assert(Number(await slider.inputValue())>65)
    await click(page.locator('#next'))
    views.push(await loaded())
    assert.equal(views[1].key,hotels ? '#sweep' : '#apex')
    if (width===844) {
      for(let n=2; n<await page.locator('nav button').count();n++){
        await click(page.locator('#next'))
        views.push(await loaded())
      }
      assert.equal(new Set(views.map(v=>v.key)).size,8)
      await click(page.locator('#next'))
      assert.equal((await loaded()).key,first)
      await click(page.locator('#back'))
      assert.equal((await loaded()).key,last)
      await page.reload({waitUntil:'domcontentloaded'})
      assert.equal((await loaded()).key,last)
      await click(page.getByRole('button',{name:hotels?'雅辰入口':'起終點',exact:true}))
      assert.equal((await loaded()).key,hotels ? '#arrival' : '#start')
      await snap(hotels ? 'arrival' : 'grid')
      await page.goto(pageName+'#rain')
      await page.waitForFunction(label=>document.querySelector('#name').textContent===label,hotels?'酒店夜雨':'夜雨剎車區')
      assert.equal((await loaded()).key,'#rain')
    }
    if(width===390){
      await page.locator('video').scrollIntoViewIfNeeded()
      await click(page.getByRole('button',{name:chapters[2],exact:true}))
      await page.waitForFunction(()=>{
        const v=document.querySelector('video')
        return v.currentTime>19.5 && v.currentTime<26 && !v.paused
      })
      const time=await page.locator('video').evaluate(v=>{v.pause();return v.currentTime})
      await click(page.locator('[data-film="0"]'))
      await page.waitForFunction(t=>{
        const v=document.querySelector('video')
        return v.readyState>=2 && Math.abs(v.currentTime-t)<.4
      },time,{timeout:30000})
      await snap('film')
      assert.equal(media.size,2)
      await page.locator('video').evaluate(v=>v.play())
      await page.waitForFunction(t=>document.querySelector('video').currentTime > t+.4,time)
      await click(page.locator('[data-film="1"]'))
      await page.waitForFunction(t=>{
        const v=document.querySelector('video')
        return v.readyState>=2 && !v.paused && v.currentTime > t+.6
      },time,{timeout:30000})
      for(const n of [3,1,0]){
        const label = chapters[n]
        await click(page.getByRole('button',{name:label,exact:true}))
        await page.waitForFunction(i=>{
          const v=document.querySelector('video')
          return !v.paused && Math.floor(v.currentTime/v.duration*4)===i &&
            document.querySelectorAll('.chapters button')[i].getAttribute('aria-current')==='true'
        },n,{timeout:15000})
      }
    }
    assert.deepEqual(issues,[])
    fs.writeFileSync(path.join(evidence,'viewer-'+width+'.json'),JSON.stringify({size,views,media:[...media],issues},null,2))
    console.log('PASS',width,height,views.map(v=>v.key).join(' '),media.size,'films')
  } finally {await page.close()}
}

;(async()=>{
  const browser = await webkit.launch({executablePath:process.env.WK})
  try {
    await inspect(browser,390,844,true)
    await inspect(browser,844,390,true)
    await inspect(browser,1366,900,false)
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
