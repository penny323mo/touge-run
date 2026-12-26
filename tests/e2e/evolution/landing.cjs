// Check the layout handover from the first still to the in-engine road.
// The WASM request waits for the initial screenshot. Do not use this run as load timing.
// Use an ephemeral profile so saved controls and car selection cannot leak in.
const { webkit, devices } = require('playwright')
const fs=require('node:fs'), path=require('node:path'), assert=require('node:assert/strict')
const [url, dir, ...labels]=process.argv.slice(2)
assert(['127.0.0.1','localhost'].includes(new URL(url).hostname))
const cases={wide:[844,390], se:[568,320], tablet:[1024,768], tall:[390,844], phone:[667,320], desk:[1366,768], short:[812,375]}
async function shoot(browser,name){
  const [width,height]=cases[name]
  const viewport={width,height}
  const options={...devices['iPhone 13'],viewport,screen:viewport,deviceScaleFactor:3}
  if(name==='tablet') Object.assign(options,{deviceScaleFactor:2})
  if(name==='desk') Object.assign(options,{deviceScaleFactor:1,hasTouch:false,isMobile:false,userAgent:undefined})
  if(name==='wide') options.recordVideo={dir:path.join(process.env.TMPDIR,'output'),size:viewport}
  const ctx=await browser.newContext(options)
  const p=await ctx.newPage()
  const errors=[],frames=[],requests=[]
  let release
  const stillShown=new Promise(resolve=>{release=resolve})
  await p.route('**/*.wasm',async route=>{await stillShown;await route.continue()})
  p.on('request',r=>{if(/^https?:/.test(r.url()))requests.push(new URL(r.url()).pathname)})
  const file=k=>path.join(dir,name+'-'+k)
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if(/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))errors.push(m.text().slice(0,240))})
  const snap=async tag=>{
    const state=await p.evaluate(()=>({
      t: Math.round(performance.now()), ready:!!document.querySelector('#launch.ready'),
      scale: Number(devicePixelRatio), visible:[innerWidth,innerHeight],
      buttons: Array.from(document.querySelectorAll('#launch [data-launch]'),b=>{
        const {x,y,width,height}=b.getBoundingClientRect()
        return {name:b.dataset.launch,x,y,width,height,top:document.elementFromPoint(x+width/2,y+height/2)===b,fit:b.clientWidth+1>=b.scrollWidth}
      })
    }))
    frames.push({tag,...state})
    await p.screenshot({path:file(tag+'.jpg'),quality:96,scale:'css'})
    return state
  }
  try{
    await p.goto(url+'?lang='+(['phone','tall','wide'].includes(name)?'zh':'en'),{waitUntil:'domcontentloaded',timeout:45000})
    await p.waitForFunction(()=>document.querySelector('#launch [data-launch=sunset]')!=null)
    const first=await snap('1')
    assert(!first.ready)
    release()
    await p.waitForSelector('#launch.ready',{timeout:48000})
    await p.waitForTimeout(600)
    const live=await snap('2')
    assert(live.ready)
    assert.deepEqual(first.buttons,live.buttons)
    assert.equal(live.buttons.length,6)
    for(const b of live.buttons) assert(b.x>=-1&&b.y>=-1&&b.x+b.width<=width+1&&b.y+b.height<=height+1&&b.top&&b.fit,JSON.stringify(b))
    if(name==='wide'){
      await p.waitForTimeout(1500)
      await snap('3')
      await p.locator('[data-launch=mode]').tap()
      await p.waitForFunction(()=>!document.querySelector('#launch'))
      await p.waitForTimeout(650)
      await snap('custom')
    }
    assert.deepEqual(errors,[])
    assert(!requests.some(name=>/^\/(passes|views|sunset)\/|\.(mp4|webm)$/.test(name)), 'gallery loaded during menu handover')
    console.log(name,'OK',first.t,live.t)
  } finally {
    release()
    fs.writeFileSync(file('handover.json'),JSON.stringify({frames,errors,requests,heldWasm:true},null,2))
    await ctx.close()
    if(p.video()) await p.video().saveAs(file('handover.webm'))
  }
}
;(async()=>{
  fs.mkdirSync(dir,{recursive:true})
  const browser=await webkit.launch()
  try{for(const name of labels.length?labels:Object.keys(cases))await shoot(browser,name)}
  finally{await browser.close()}
})().catch(error=>{console.error(error);process.exitCode=1})
