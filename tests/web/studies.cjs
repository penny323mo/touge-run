// Exercise the published HTML with real vehicle samples, all map extents and phone controls.
const assert=require('node:assert/strict')
const fs=require('node:fs'),path=require('node:path')
const {webkit,chromium,devices}=require('playwright')
const [site,out]=process.argv.slice(2)
const atlas=require('../../docs/specs/hong-kong/atlas.json')
const source=require('../../docs/specs/hong-kong/data/imagery-sources.json')
const {laps}=require('../../evidence/web/evolution-20261230/garage/exploration.json')
fs.mkdirSync(out,{recursive:true})
async function check(mobile){
 const name=mobile?'webkit':'chromium'
 const browser=await (mobile?webkit:chromium).launch(mobile?{executablePath:process.env.WK}:{channel:'chromium'})
 const images=new Set(),errors=[],routes=[],speeds=[]
 try {
  const page=await browser.newPage(mobile?{...devices['iPhone 13'],viewport:{width:390,height:844}}:{viewport:{width:1350,height:840}})
  const loc=s=>page.locator(s)
  page.on('pageerror',e=>errors.push(e.message))
  page.on('response',r=>{
   const url=new URL(r.url())
   if(r.status()>=400)errors.push([url.pathname,r.status()])
   if(r.ok()&&url.pathname.includes('/hk/'))images.add(path.basename(url.pathname))
  })
  async function shot(id){
   assert(await page.evaluate(()=>document.body.scrollWidth<=window.innerWidth),'overflow '+id)
   await page.screenshot({path:path.join(out,name+'-'+id+'.jpg'),scale:'css',quality:86})
  }
  await page.goto(site+'hong-kong.html',{waitUntil:'load'})
  assert.equal(await loc('select option').count(),8)
  for(const [key,r] of Object.entries(atlas.routes)){
   if(await loc('select').isVisible())await loc('select').selectOption(key)
   else await loc('[data-id="'+key+'"]').click()
   await loc('[data-id="'+key+'"][aria-current=true]').waitFor({state:'attached'})
   await page.waitForFunction(()=>document.querySelector('#images').children.length>0)
   await page.waitForLoadState('load')
   await page.evaluate(async()=>Promise.all([...document.querySelectorAll('#images image')].map(n=>{
    const i=new Image();i.src=n.getAttribute('href');return i.decode()
   })))
   assert.equal(await loc('#images image').count(),atlas.zones[r.zone].tiles.length)
   assert(!await loc('#offline').isVisible())
   assert.equal(+await loc('#seek').getAttribute('max'),Math.ceil(r.length))
   const track={harbour_underpass:'TRK-16',twisk:'TRK-17'}[key]
   assert.equal(await loc('#race').isVisible(),Boolean(track))
   const href=await loc('#race').getAttribute('href')
   if(track) assert.equal(new URL(href,site).searchParams.get('track'),track)
   else assert.equal(href,null)
   assert.equal(await loc('#profilepin').count(),r.checks.ground_context.length?1:0)
   if(key==='harbour_underpass')await shot('map')
   const first=await loc('#dot').getAttribute('transform')
   await loc('#stops button').nth(1).click()
   const second=await loc('#dot').getAttribute('transform')
   assert(!second.includes('NaN')&&second!==first)
   const box=await loc('#map').getAttribute('viewBox')
   await loc('#follow').click()
   assert.notEqual(await loc('#map').getAttribute('viewBox'),box)
   await loc('#follow').click()
   routes.push([key,await loc('#title').textContent(),+await loc('#seek').inputValue()])
   if(key==='twisk'){
    await loc('#play').click()
    await page.waitForFunction(prev=>+document.querySelector('#seek').value>prev+10,routes.at(-1)[2])
    await loc('#play').click()
    await loc('#map').scrollIntoViewIfNeeded()
    await shot('pass')
   }
  }
  assert.deepEqual([...images].sort(),Object.keys(source.sha256).sort())
  if(mobile){
   await page.setViewportSize({width:320,height:568})
   await page.evaluate(()=>scrollTo(0,0));await shot('map-small')
   await page.setViewportSize({width:844,height:390});await shot('map-wide')
   await page.setViewportSize({width:390,height:844})
  }
  await page.goto(site+'garage.html',{waitUntil:'load'})
  await shot('garage')
  for(let n=0;n<4;n++){
   await loc('[data-case="'+n+'"]').click()
   assert.equal(await loc('#chart .trace').count(),3)
   assert.equal(await loc('#runs tbody tr').count(),3)
   for(const [section,d] of [740,1530].entries()){
    await loc('[data-section="'+section+'"]').click()
    assert.equal(+await loc('#seek').inputValue(),d)
    for(const run of laps.slice(n*3,n*3+3)){
     const [_,s,v]=run.samples.filter(a=>a[1]>=274&&a[1]<=1824).reduce((p,q)=>Math.abs(q[1]-d)<Math.abs(p[1]-d)?q:p)
     const label=loc('#'+run.model+'-speed')
     assert.equal(+await label.getAttribute('data-sample'),s)
     assert(Math.abs(+await label.textContent()-v)<.051)
     speeds.push([n,d,run.model,s,v])
    }
   }
   if(n===1){await loc('#chart').scrollIntoViewIfNeeded();await shot('plot')}
  }
  for(const mode of ['lap','flat']){
   await loc('[data-mode="'+mode+'"]').click()
   assert.equal(await loc('#fleet tbody tr').count(),8)
   assert.equal(await loc('[data-mode="'+mode+'"]').getAttribute('aria-pressed'),'true')
  }
  if(mobile){
   await page.setViewportSize({width:320,height:568});await shot('garage-small')
   await page.setViewportSize({width:844,height:390});await shot('garage-wide')
  }
  assert.deepEqual(errors,[])
  fs.writeFileSync(path.join(out,name+'.json'),JSON.stringify({site,routes,images:images.size,speeds,errors},null,2)+'\n')
  console.log(name,routes.length,images.size,speeds.length,'OK')
 } finally {await browser.close()}
}
check(true).then(()=>check(false)).catch(e=>{console.error(e);process.exitCode=1})
