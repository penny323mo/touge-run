// Confirm the pair, controls and launch destination on the shipped static pages.
// Only the local recovery test interferes with a request.
const {webkit, chromium, devices} = require('playwright')
const fs = require('node:fs')
const path = require('node:path')
const assert = require('node:assert/strict')
const [site, dir, proof=path.join(__dirname,'../../evidence/web/evolution-20261231/r36/views')] = process.argv.slice(2)
const evidence = JSON.parse(fs.readFileSync(path.join(proof,'selection.json')))
const names = ['nose','lip','tail','wing','straight','brake','harbour','c1']
const routes = ['15/day/clear','15/day/clear','16/dusk/clear','18/night/rain']
const root = new URL(site)
const local = ['127.0.0.1','localhost'].includes(root.hostname)
const pairs = id => evidence.pairs[id].webp.map(hash => hash.slice(0,20)+'.webp')
fs.mkdirSync(dir,{recursive:true})

async function review(name,width,height) {
  const phone = name !== 'desktop'
  const browser = await (phone ? webkit.launch({executablePath:process.env.WK}) : chromium.launch({channel:'chromium'}))
  const log = {name,version:browser.version(),width,height,seen:[],shots:[],errors:[]}
  try {
    const p = await browser.newPage({
      ...(phone ? devices['iPhone 13'] : {}),
      viewport:{width,height}, screen:{width,height}, deviceScaleFactor:phone ? 2 : 1,
    })
    const at = q=>p.locator(q)
    const tap = q=>phone ? at(q).tap() : at(q).click()
    const snap = id=>p.screenshot({path:path.join(dir,name+'-'+id+'.png'),scale:'css'})
    p.on('pageerror',e=>log.errors.push(e.message))
    p.on('response',r=>{
      const x = new URL(r.url()).pathname
      if (r.status()>=400) log.errors.push([r.status(),x])
      if (x.includes('/concept/')) log.seen.push(path.basename(x))
    })
    const ready = async id=>{
      await at('#stage[aria-busy=false] #photos .moving img').waitFor({state:'visible'})
      assert.equal(await at('#drag').isEnabled(),true)
      assert.equal(await at('#overlay').isHidden(),true)
      assert.equal(await at('#scenes button[aria-pressed=true]').getAttribute('data-id'),id)
      const images = await at('#photos img').evaluateAll(nodes=>Promise.all(nodes.map(async img=>{
        await img.decode()
        return [img.src.split('/').pop(),img.naturalWidth,img.naturalHeight]
      })))
      const i = names.indexOf(id)
      assert.deepEqual(images,pairs(id).map(f=>[f,...(i<4?[1558,720]:[1584,732])]))
      assert.equal(path.basename(await at('#full').getAttribute('href')),images[1][0])
      const play = new URL(await at('#play').getAttribute('href'),site)
      assert.equal(play.origin+play.pathname,root.origin+root.pathname)
      const values = {lang:'zh'}
      if (i<4) values.garage = 'gt'
      else {
        const [trk,time,weather] = routes[i-4].split('/')
        Object.assign(values,{track:'TRK-'+trk,car:'gt',time,weather})
      }
      assert.deepEqual(Object.fromEntries(play.searchParams),values)
      const fit = await p.evaluate(()=>({
        width:document.documentElement.scrollWidth,
        bottom:['#play','.actions','#scenes'].map(q=>document.querySelector(q).getBoundingClientRect().bottom+window.scrollY)
      }))
      assert(fit.width<=width,JSON.stringify(fit))
      assert(Math.max(...fit.bottom)<=height+1,JSON.stringify(fit))
      return {id,images,play:play.search,fit}
    }
    await p.goto(new URL('garage.html#gt',site).href,{waitUntil:'load'})
    await at('#pit-car').evaluate(img=>img.decode())
    assert.equal(log.seen.length,0)
    const entry = await at('#study-entry').boundingBox()
    assert(entry && entry.height>=44 && entry.x>=0 && entry.x+entry.width<=width && entry.y>=0 &&
      entry.y+entry.height<=height,JSON.stringify(entry))
    assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
    log.entry = entry
    await snap('garage')
    await tap('#study-entry')
    await p.waitForURL(/\/concept\.html/)
    assert.deepEqual(await at('#scenes button').evaluateAll(bs=>bs.map(b=>b.dataset.id)),names)
    for (const [i,id] of names.entries()) {
      if (i) await tap('[data-id="'+id+'"]')
      log.shots.push(await ready(id))
      if (!i) assert.deepEqual(log.seen.slice().sort(),pairs(id).sort())
      if (id==='tail'||!i) await snap(id)
      if (id==='brake') {
        await tap('#zoom')
        assert.equal(await at('#zoom').getAttribute('aria-pressed'),'true')
        assert((await at('#photos img').first().boundingBox()).width>2*(await at('#stage').boundingBox()).width)
        await snap('zoom')
        await tap('#zoom')
        assert.equal(await at('#zoom').getAttribute('aria-pressed'),'false')
      }
    }
    assert.equal(new Set(log.seen).size,16)
    for (const n of [100,0,50]) {
      await tap('[data-cut="'+n+'"]')
      assert.equal(await at('#drag').inputValue(),String(n))
      assert.equal(await at('#bar').isHidden(),n!==50)
      assert.equal(await at('#old').isHidden(),n===0)
      assert.equal(await at('#new').isHidden(),n===100)
    }
    const drag = at('#drag'), box = await drag.boundingBox()
    if (phone) {
      await p.touchscreen.tap(box.x+.26*box.width,box.y+box.height/2)
    } else {
      await drag.press('ArrowRight')
      assert.equal(await drag.inputValue(),'51')
      await p.mouse.move(box.x+.51*box.width,box.y+box.height/2)
      await p.mouse.down()
      await p.mouse.move(box.x+.26*box.width,box.y+box.height/2,{steps:8})
      await p.mouse.up()
    }
    log.split = Number(await drag.inputValue())
    assert(log.split>16 && log.split<33,log.split)
    await tap('[data-cut="50"]')
    for (const id of ['nose','wing','harbour']) await tap('[data-id="'+id+'"]')
    await ready('harbour')
    await p.reload({waitUntil:'load'})
    await ready('harbour')
    if (local && name==='landscape') {
      const url = new URL('concept/'+pairs('c1')[1],site).href
      await p.route(url,route=>route.abort('failed'),{times:1})
      await tap('[data-id="c1"]')
      await at('#retry').waitFor()
      assert.equal(await drag.isDisabled(),true)
      assert.equal(await at('#photos img').count(),0)
      await tap('#retry')
      await ready('c1')
      log.recovery = true
    }
    assert.deepEqual(log.errors,[])
    fs.writeFileSync(path.join(dir,name+'.json'),JSON.stringify(log,null,2)+'\n')
    console.log(name,log.shots.length,'compared, split',log.split,'recovery',!!log.recovery)
  } finally { await browser.close() }
}
;(async()=>{
  await review('landscape',844,390)
  await review('portrait',390,844)
  await review('short',568,320)
  await review('small',320,568)
  await review('desktop',1280,720)
})().catch(e=>{console.error(e);process.exitCode=1})
