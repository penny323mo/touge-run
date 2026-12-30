// Test the real Pages player without loading the game. A separate full-download hash check covers the asset.
const fs = require('node:fs')
const assert = require('node:assert/strict')
const {chromium,webkit,devices} = require('playwright')
const [site,out] = process.argv.slice(2)
const hosted = new URL(site).protocol === 'https:'
fs.mkdirSync(out,{recursive:true})
async function check(engine,kind){
 const mobile=kind==='webkit'
 const browser=await engine.launch(mobile ? {executablePath:process.env.WK} : {channel:'chromium'})
 try {
  const p=await browser.newPage(mobile ? {...devices['iPhone 13'],viewport:{width:390,height:844}} : {viewport:{width:1365,height:768}})
  const errors=[],receipts=[]
  p.on('pageerror',e=>errors.push(e.message))
  p.on('response',r=>{if(r.status()>=400)errors.push([r.status(),new URL(r.url()).pathname])})
  await p.goto(site+'lap.html',{waitUntil:'domcontentloaded'})
  const b=p.locator('nav button')
  assert.equal(await b.count(),8)
  assert.equal(await p.locator('.get').getAttribute('href'),'macau-gt.mp4')
  assert.equal(await p.locator('.get').getAttribute('download'),'Touge-Run-Macau-GT.mp4')
  await p.waitForFunction(()=>document.querySelector('video').readyState>=1,null,{timeout:45000})
  const before=await p.evaluate(()=>{
   const v=document.querySelector('video')
   return [v.duration,v.videoWidth,v.videoHeight,document.body.scrollWidth<=innerWidth,v.paused,v.poster.endsWith('/macau-gt.jpg')]
  })
  assert(Math.abs(before[0]-215.73)<.1)
  assert.deepEqual(before.slice(1),[1920,1080,true,true,true])
  await p.screenshot({path:out+'/'+kind+'-review.jpg',scale:'css'})
  const chapters=[0,26.4,46.667,71.997,114.13,157.06,195.193,208.796]
  for(const i of hosted?[1,5,7]:[0,1,2,3,4,5,6,7]){
    if(mobile)await b.nth(i).tap()
    else await b.nth(i).click()
    await p.waitForFunction(({i,t})=>{
      const v=document.querySelector('video')
      return !v.seeking&&!v.paused&&v.readyState>=2&&v.currentTime>=t+.25&&v.currentTime<t+5&&
       document.querySelectorAll('nav button')[i].getAttribute('aria-current')==='true'
    },{i,t:chapters[i]},{timeout:40000})
    receipts.push(await p.locator('video').evaluate(v=>{v.pause();return v.currentTime}))
  }
  await p.locator('video').evaluate(v=>v.play())
  await p.waitForFunction(()=>document.querySelector('video').ended,null,{timeout:35000})
  await p.screenshot({path:out+'/'+kind+'-flag.jpg',scale:'css'})
  const final=await p.locator('video').evaluate(v=>[v.currentTime,v.ended,v.error?.code||null])
  assert(final[1]&&!final[2])
  if(mobile){
    await p.setViewportSize({width:844,height:390})
    assert.equal(await p.evaluate(()=>document.body.scrollWidth<=innerWidth),true)
    await p.screenshot({path:out+'/landscape.jpg',scale:'css'})
  }
  assert.deepEqual(errors,[])
  const receipt={kind,browser:browser.version(),before,receipts,final,errors}
  fs.writeFileSync(out+'/'+kind+'.json',JSON.stringify(receipt,null,2)+'\n')
  console.log(kind,receipts.length,'chapters',final)
 }finally{await browser.close()}
}
;(async()=>{await check(webkit,'webkit');await check(chromium,'chromium')})().catch(e=>{console.error(e);process.exitCode=1})
