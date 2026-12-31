// Capture the load and first sector, never the browser's unrelated tabs.
const { webkit, devices } = require('playwright')
const assert = require('node:assert/strict'), fs = require('node:fs'), monitorMemory = require('./sizes.js')
const [url, save, expected] = process.argv.slice(2)
assert.equal(new URL(url).hostname, '127.0.0.1')
assert(!fs.existsSync(save))
const query = '?track=TRK-18&car=gt&auto=1&ghost=0&lang=zh&time=day&weather=clear&dir=rev'
;(async () => {
  const b = await webkit.launch({executablePath:process.env.WK})
  try {
    const page = await b.newPage({...devices['iPhone 13'], viewport:{width:844,height:390},screen:{width:844,height:390},deviceScaleFactor:3})
    const errors = []
    page.on('pageerror', e => errors.push(e.message))
    page.on('console', m => {if (/SCRIPT ERROR|ERROR:|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0,180))})
    const build = await (await page.request.get(url+'BUILD_MANIFEST.json')).json()
    assert(build.commit.startsWith(expected))
    await page.addInitScript(monitorMemory)
    await page.goto(url+query, {waitUntil:'domcontentloaded',timeout:60000})
    const rows = await page.evaluate(async () => {
      const samples = []
      for (let tick=0; tick<180; tick++) {
        const r=window.__tougeRun
        const sizes = window.__sampleWasmSize()
        samples.push([Math.round(performance.now()),sizes,r?.race?.time_ms,r?.run?.progress,r?.telemetry?.speed_kmh,r?.race?.phase,r?.car,r?.reverse,r?.quality])
        if(r?.race?.phase==='RUNNING' && r?.race?.time_ms>28000) return samples
        await new Promise(resolve=>setTimeout(resolve,450))
      }
      throw Error('did not reach 28 seconds')
    })
    const last=rows[rows.length-1]
    assert.equal(last[5],'RUNNING')
    assert(last[3]>.04 && last[4]>45 && last[7])
    assert.equal(last[6],'gt')
    assert.equal(last[8].render_scale,1)
    assert.equal(last[8].msaa,2)
    assert(Math.max(...last[1])>20000000)
    assert.deepEqual(errors,[])
    const packet={commit:build.commit, browser:b.version(), query, fields:['relative_ms','wasm_capacity_bytes','race_ms','progress','kmh','phase','car','reverse','quality'], samples:rows,errors}
    fs.writeFileSync(save,JSON.stringify(packet)+'\n')
    console.log(expected, last.slice(0,8), Math.max(...rows.flatMap(r=>r[1])))
  } finally { await b.close() }
})().catch(e=>{console.error(e.message);process.exitCode=1})
