// WebKit touch at 844x390. The in-game menu is a Godot canvas, so the
// returned menu is a visual readback, not stale telemetry from the old scene.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs'), path = require('node:path')
const [url, out, ...choices] = process.argv.slice(2)
const screen = {width:844,height:390}
const targets = {tokyo:'TRK-18',harbour:'TRK-16',twisk:'TRK-17',macau:'TRK-15'}
const coords = {pause:[806,34],controls:[542,317],line:[514,96],back:[329,349],
  resume:[422,152],restart:[330,215],leave:[514,215]}

async function exercise(browser, key) {
  const p = await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
  const log = [], errors = []
  p.on('pageerror',e=>errors.push(e.message))
  p.on('console',m=>{if (/SCRIPT ERROR|ERROR:|Shader compilation failed/.test(m.text())) errors.push(m.text().slice(0,150))})
  const shot = tag=>p.screenshot({path:path.join(out,key+'-'+tag+'.png'),scale:'css'})
  const tap = async target => {
    await p.touchscreen.tap(...coords[target])
    await p.waitForTimeout(370)
  }
  const seen = async (label,paused,line,phase='RUNNING') => {
    await p.waitForFunction(([paused,line,phase])=>{
      const t = window.__tougeRun
      return t?.race.phase===phase && t.paused===paused && t.coach.line===line
    }, [paused,line,phase], {timeout:15000})
    log.push({label,paused,line,phase})
  }
  try {
    await p.goto(url+'?lang=zh',{waitUntil:'domcontentloaded',timeout:90000})
    await p.waitForFunction(()=>window.__tougeStartup?.marks?.engine,null,{timeout:120000})
    await p.locator('[data-launch='+key+']').tap()
    await p.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:120000})
    const info = await p.evaluate(()=>({id:window.__tougeRun.track, build:window.__tougeRun.build, initial:window.__tougeRun.coach.line}))
    assert.equal(info.id, targets[key])
    await tap('pause')
    await seen('pause',true,info.initial)
    await tap('controls')
    await tap('line')
    await seen('toggle',true,!info.initial)
    await shot('options')
    await tap('back')
    await tap('resume')
    await seen('drive',false,!info.initial)
    await tap('pause')
    await tap('restart')
    await seen('restart',false,!info.initial,'COUNTDOWN')
    await seen('new run',false,!info.initial)
    await tap('pause')
    await tap('controls')
    await tap('line')
    await seen('restore',true,info.initial)
    await tap('back')
    await tap('leave')
    await p.waitForTimeout(2600)
    await shot('menu')
    assert.deepEqual(errors,[])
    fs.writeFileSync(path.join(out,key+'.json'),JSON.stringify({info,log,errors},null,2)+'\n')
    console.log(key,info.id,log.length,'verified')
  } catch(e) {
    await shot('error').catch(()=>{})
    console.error(key,errors.slice(0,4))
    throw e
  } finally { await p.close() }
}

;(async()=>{
 fs.mkdirSync(out,{recursive:true})
 const browser=await webkit.launch({executablePath:process.env.WK})
 try { for (const key of choices.length?choices:Object.keys(targets)) await exercise(browser,key) }
 finally {await browser.close()}
})().catch(e=>{console.error(e); process.exitCode=1})
