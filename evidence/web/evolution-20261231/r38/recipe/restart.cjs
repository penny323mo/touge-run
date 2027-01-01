// Recheck a timed-out WebKit restart on the published Tokyo track.
// New browser profile. Touch menus as in r32/recipe/touch.cjs, keyboard throttle as in special_launch.cjs.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs'), path = require('node:path')
const { performance } = require('node:perf_hooks')
const [manifest, out] = process.argv.slice(2)
const expected = JSON.parse(fs.readFileSync(manifest, 'utf8')).commit
const url = 'https://penny323mo.github.io/touge-run/?lang=zh'
const screen = {width:844,height:390}
const points = {pause:[806,34],controls:[542,317],line:[514,96],back:[329,349],
  resume:[422,152],restart:[330,215]}

async function check() {
  fs.mkdirSync(out)
  const browser = await webkit.launch({executablePath:process.env.WK})
  try {
    const page = await browser.newPage({...devices['iPhone 13'],viewport:screen,screen,deviceScaleFactor:3})
    const errors = [], attempts = []
    const write = () => fs.writeFileSync(path.join(out,'results.json'),
      JSON.stringify({engine:browser.version(),screen,expected,attempts,errors},null,2)+'\n')
    page.on('pageerror',e=>errors.push(e.message))
    page.on('console',m=>{
      if (/SCRIPT ERROR|ERROR:|Shader compilation failed|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0,150))
    })
    const shot = tag=>page.screenshot({path:path.join(out,tag+'.png'),scale:'css'})
    async function tap(name) {
      await page.touchscreen.tap(...points[name])
      await page.waitForTimeout(370)
    }
    async function seen(phase,paused,line) {
      await page.waitForFunction(([phase,paused,line])=>{
        const r=window.__tougeRun
        return r?.race.phase===phase && r.paused===paused && r.coach.line===line
      },[phase,paused,line],{timeout:15000})
    }
    try {
      await page.goto(url,{waitUntil:'domcontentloaded',timeout:90000})
      await page.waitForFunction(()=>window.__tougeStartup?.marks?.engine,null,{timeout:120000})
      await page.locator('[data-launch=tokyo]').tap()
      await page.waitForFunction(()=>window.__tougeRun?.race?.phase==='RUNNING',null,{timeout:120000})
      const initial=await page.evaluate(()=>window.__tougeRun.coach.line)
      await tap('pause')
      await seen('RUNNING',true,initial)
      await tap('controls')
      await tap('line')
      await seen('RUNNING',true,!initial)
      await tap('back')
      await tap('resume')
      await seen('RUNNING',false,!initial)
      for (let index=1;index<=3;++index) {
        await tap('pause')
        await seen('RUNNING',true,!initial)
        const attempt={index}
        attempts.push(attempt)
        const start=performance.now()
        await tap('restart')
        await seen('COUNTDOWN',false,!initial)
        attempt.countdown_ms=Math.round(performance.now()-start)
        await seen('RUNNING',false,!initial)
        attempt.running_ms=Math.round(performance.now()-start)
        await shot('ready-'+index)
        await page.keyboard.down('ArrowUp')
        try {
          await page.waitForFunction(()=>window.__tougeRun.telemetry.speed_kmh>42,null,{timeout:15000})
        } finally {await page.keyboard.up('ArrowUp')}
        const sample=await page.evaluate(()=>{
          const r=window.__tougeRun
          return {track:r.track,car:r.car,build:r.build.commit,phase:r.race.phase,
            speed:r.telemetry.speed_kmh,hits:r.telemetry.wall_hits,valid:r.race.valid,line:r.coach.line}
        })
        attempt.sample=sample
        await shot('moving-'+index)
        write()
        assert.deepEqual([sample.track,sample.car,sample.build,sample.phase,sample.line],
          ['TRK-18','gt',expected,'RUNNING',!initial])
        assert(sample.speed>40 && sample.hits===0 && sample.valid)
        assert.deepEqual(errors,[])
        console.log('Restart',index,attempt.running_ms,'ms',sample.speed,'km/h')
      }
      await tap('pause')
      await tap('controls')
      await tap('line')
      await seen('RUNNING',true,initial)
      assert.deepEqual(errors,[])
      write()
    } catch (e) {
      write()
      await shot('error').catch(()=>{})
      throw e
    }
  } finally {await browser.close()}
}
check().catch(e=>{console.error(e);process.exitCode=1})
