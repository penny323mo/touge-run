// Verify the real published selector, both camera images, and the two
// different control protocols. The gameplay launch is a separate test.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {webkit, chromium, devices} = require('playwright')
const [site, out, proof = path.join(__dirname, '../../evidence/web/evolution-20261231/r33')] = process.argv.slice(2)
const load = name => JSON.parse(fs.readFileSync(path.join(proof, name)))
const views = load('gallery/photos.json')
const {e7flat, e7guia} = load('test/laps.json')
const cars = ['gt','sprint','roadster','apex','vector','kart','formula','grandprix','moto']
fs.mkdirSync(out,{recursive:true})

async function run(name,width,height) {
  const phone = name !== 'desktop'
  const engine = phone ? webkit : chromium
  const browser = await engine.launch(phone ? {executablePath:process.env.WK} : {})
  const errors = [], checks = []
  try {
    const tab = await browser.newPage({
      ...(phone ? devices['iPhone 14'] : {}),
      viewport:{width,height}, deviceScaleFactor:phone ? 2 : 1
    })
    tab.on('pageerror',e=>errors.push(e.message))
    tab.on('response',r=>{if (r.status()>=400) errors.push([r.status(),new URL(r.url()).pathname])})
    const loc = q=>tab.locator(q)
    const select = q=>phone ? loc(q).tap() : loc(q).click()
    await tab.goto(new URL('garage.html#grandprix',site).href,{waitUntil:'load',timeout:90000})
    await loc('#pit-car').evaluate(i=>i.decode())
    assert.equal(await loc('#car-title').textContent(),'GRAND PRIX')
    assert.deepEqual(await loc('#choices button').evaluateAll(bs=>bs.map(b=>b.dataset.car)),cars)
    const viewport = await tab.evaluate(()=>({
      right:document.documentElement.scrollWidth,
      action:document.querySelector('#test-drive').getBoundingClientRect().bottom,
      angles:document.querySelector('#angles').getBoundingClientRect().bottom
    }))
    assert(viewport.right <= width, 'horizontal overflow')
    assert(viewport.action <= height,'test drive not visible on first screen')
    if (width >= 844) assert(viewport.angles <= height,'camera switch hidden below fold')
    await tab.screenshot({path:path.join(out,name+'.png')})
    for (const id of cars) {
      await select('[data-car="'+id+'"]')
      const url = new URL(await loc('#test-drive').evaluate(e=>e.href))
      assert.equal(url.pathname,new URL(site).pathname)
      assert.equal(url.origin,new URL(site).origin)
      assert.deepEqual(Object.fromEntries(url.searchParams),{lang:'zh',track:'TRK-15',time:'day',weather:'clear',car:id})
      assert.equal(await loc('[data-car][aria-pressed=true]').getAttribute('data-car'),id)
      assert.equal(await tab.evaluate(()=>location.hash),'#'+id)
      for (const angle of ['trackside','chase']) {
        await select('[data-angle="'+angle+'"]')
        const [photo,size] = await loc('#pit-car').evaluate(async i=>{await i.decode();return [i.getAttribute('src'),[i.naturalWidth,i.naturalHeight]]})
        assert.equal(photo,'garage/'+views[id][angle].sha256.slice(0,20)+'.webp')
        assert.deepEqual(size,[1280,720])
        assert.equal(await loc('#photo-mark').textContent(),Math.round(views[id][angle].m)+' m　'+views[id][angle].kmh.toFixed(1)+' km/h')
        if (id==='moto' && angle==='chase' && name==='phone') {
          await tab.evaluate(()=>window.scrollTo(0,0))
          await tab.screenshot({path:path.join(out,'bike.png')})
        }
      }
      for (const style of ['paced','flat']) {
        await select('[data-style="'+style+'"]')
        const lap = (style==='flat'?e7flat:e7guia).find(l=>l.id===id && !l.reverse && l.weather==='clear' && l.brake===(style==='flat'?10:5))
        const values = await tab.evaluate(()=>['launch','top-speed','first-brake','roll-on'].map(k=>Number(document.getElementById(k).textContent.replace(/,/g,''))))
        assert.deepEqual(values,[+lap.t100.toFixed(2),+lap.max_kmh.toFixed(1),lap.straights[1].brake_m,lap.straights[1].gain_kmh])
        assert.equal(await tab.evaluate(()=>document.documentElement.scrollWidth),width)
        checks.push({id,style,values})
      }
    }
    if(!phone){
      await loc('[data-car="gt"]').focus()
      await tab.keyboard.press('Enter')
      assert.equal(await loc('#car-title').textContent(),'CONCEPT GT')
    }
    await select('#garage a[href="#kart"]')
    assert.equal(await loc('#car-title').textContent(),'KART 125')
    assert((await loc('#choices').boundingBox()).y >= -2)
    assert.deepEqual(errors,[])
    fs.writeFileSync(path.join(out,name+'.json'),JSON.stringify({name,width,height,viewport,checks,errors},null,2)+'\n')
    console.log(name,viewport,checks.length)
  } finally {await browser.close()}
}

;(async()=>{
  for(const args of [['landscape',844,390],['phone',390,844],['small',320,568],['desktop',1440,900]])await run(...args)
})().catch(e=>{console.error(e);process.exitCode=1})
