// A real race may start only once its complete course is mounted.
// All failure injection is confined to a local HTTP server and a new profile.
const { webkit, devices } = require('playwright')
const fs = require('node:fs'), path = require('node:path')
const assert = require('node:assert/strict')
const [url, out, ...modes] = process.argv.slice(2)
assert.equal(new URL(url).hostname,'127.0.0.1')
const screen = {width:844,height:390}

async function exercise(browser, mode) {
  const p = await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const seen = [], errors = []
  const shot = tag=>p.screenshot({path:path.join(out,mode+'-'+tag+'.png'),scale:'css'})
  const tap = (x,y)=>p.touchscreen.tap(x,y)
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{
    if (/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST|Shader compilation failed/.test(m.text())) errors.push(m.text().slice(0,140))
  })
  let fetched = false
  await p.route('**/packs/**/course_trk18.pck',async route=>{
    if(fetched) {
      seen.push('full')
      return route.continue()
    }
    fetched = true
    seen.push(mode)
    if(mode==='truncated')
      return route.fulfill({status:200,contentType:'application/octet-stream',body:Buffer.from('GDPC-short')})
    return route.fulfill({status:503,body:'try again'})
  })
  try {
    const ready = p.waitForResponse(r=>new URL(r.url()).pathname.endsWith('course_trk18.pck'),{timeout:60000})
    await p.goto(url+'?lang=zh&track=TRK-18&car=gt&time=day&weather=clear&dir=rev&auto=1',{waitUntil:'domcontentloaded'})
    const failed = await ready
    assert.equal(failed.status(),mode==='truncated'?200:503)
    // An early response can precede the engine. Wait for Godot to reject it
    // and render the overlay before tapping its retry or menu button.
    await p.waitForFunction(()=>window.__tougeStartup?.marks?.pack_error,null,{timeout:60000})
    await p.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(()=>resolve()))))
    assert.equal(await p.evaluate(()=>!!window.__tougeRun?.race),false)
    await shot('rejected')
    let result
    if(mode==='cancel') {
      await tap(617,342)
      await p.waitForTimeout(1800)
      await shot('menu')
      assert.equal(await p.evaluate(()=>!!window.__tougeRun?.race),false)
      assert.deepEqual(seen,['cancel'])
    } else {
      await tap(733,344)
      await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING' &&
        window.__tougeRun.telemetry.speed_kmh>=35,null,{timeout:85000})
      result=await p.evaluate(()=>{const s=window.__tougeRun;return {id:s.track,rev:s.reverse,kmh:s.telemetry.speed_kmh,game:s.build.built_utc}})
      await shot('driving')
      assert.equal(result.id,'TRK-18')
      assert(result.rev)
      assert.deepEqual(seen,[mode,'full'])
    }
    assert.deepEqual(errors,[])
    fs.writeFileSync(path.join(out,mode+'.json'),JSON.stringify({seen,errors,result},null,2)+'\n')
    console.log(mode,seen,result?.kmh)
  } catch(e) {
    await shot('error').catch(()=>{})
    console.error(mode,seen,errors.slice(0,3))
    throw e
  } finally {await p.close()}
}

;(async()=>{
  fs.mkdirSync(out,{recursive:true})
  const browser=await webkit.launch({executablePath:process.env.WK})
  try {for(const mode of modes.length?modes:['retry','truncated','cancel']) await exercise(browser,mode)}
  finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
