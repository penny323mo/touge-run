// Diagnose WebGL variants at the real-course starts. This observer
// does extra work. Never include these samples in full-lap timing tables.
const { webkit, chromium, devices } = require('playwright')
const assert = require('node:assert/strict')
const fs = require('node:fs')
const [site, destination, engine, route, setting, limit = '15000'] = process.argv.slice(2)
assert(new URL(site).hostname === '127.0.0.1' && site.endsWith('/'))
assert(['webkit','chromium'].includes(engine) && ['15','16','17'].includes(route))
assert(['clear','rain'].includes(setting))
const reverse = process.env.MOUNTAIN_DIR === 'rev'
const query = '?track=TRK-' + route + '&car=gt&auto=1&ghost=0&lang=zh&time=' +
  (setting === 'rain' ? 'night' : 'day') + '&weather=' + setting + (reverse?'&dir=rev':'')
;(async () => {
  const browser = engine === 'webkit' ? await webkit.launch({executablePath:process.env.WK}) :
    await chromium.launch({channel:'chromium'})
  try {
    const viewport = {width:844, height:390}
    const page = await browser.newPage({...devices['iPhone 13'], viewport, screen:viewport,
      deviceScaleFactor:engine === 'webkit' ? 3 : 2})
    const errors = []
    page.on('pageerror', e => errors.push(e.message))
    page.on('console', m => {
      if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0,180))
    })
    page.on('response', r => { if (r.status() >= 400) errors.push(r.status()) })
    await page.addInitScript(() => {
      const gl = WebGL2RenderingContext.prototype
      const variants = window.programAudit = []
      const sources = new WeakMap(), attachments = new WeakMap()
      const orig = {source:gl.shaderSource, attach:gl.attachShader, link:gl.linkProgram}
      gl.shaderSource = function(shader, text) {
        sources.set(shader,text)
        return orig.source.apply(this,arguments)
      }
      gl.attachShader = function(program,shader) {
        const parts = attachments.get(program) || []
        parts.push(shader)
        attachments.set(program,parts)
        return orig.attach.apply(this,arguments)
      }
      gl.linkProgram = function(program) {
        const race = window.__tougeRun?.race
        const content = (attachments.get(program) || []).map(x=> sources.get(x)||'')
        const src = content.join('\n')
        const unique = items => [...new Set(items)]
        const symbols = unique(src.match(/\bm_[a-zA-Z][\w]*\b/g)||[])
        const flags = unique((src.match(/^#define\s+[^\r\n]+/gm)||[])
          .filter(k=>/LIGHT|SPOT|OMNI|SHADOW|INSTANC|MULTIMESH|UNSHADED|ALPHA|PASS/.test(k)))
        variants.push({phase:race?.phase||'boot', at:race?.time_ms||0, progress:race?.progress||0,
          lengths:content.map(x=>x.length),flags,symbols})
        return orig.link.apply(this,arguments)
      }
    })
    const manifest = await (await page.request.get(site+'BUILD_MANIFEST.json')).json()
    await page.goto(site+query, {waitUntil:'domcontentloaded', timeout:75000})
    await page.waitForFunction(end=>window.__tougeRun?.race?.phase==='RUNNING' &&
      !window.__tougeRun.paused && window.__tougeRun.race.time_ms>=end, Number(limit), {timeout:105000})
    const captured = await page.evaluate(() => {
      const state = window.__tougeRun
      return {game:state.build.built_utc, car:state.car, race:state.race, reverse:state.reverse, track:state.track, programs:window.programAudit}
    })
    assert.equal(captured.car, 'gt')
    assert.equal(captured.track, 'TRK-'+route)
    assert.equal(captured.reverse,reverse)
    assert.equal(captured.game, manifest.built_utc)
    assert.deepEqual(errors, [])
    const late = captured.programs.filter(r=> r.phase==='RUNNING')
    console.log(engine,query,manifest.commit.slice(0,8),captured.programs.length,'total',late.length,'after GO')
    for (const r of late) console.log('LINK',r.at,r.lengths.join(','),r.symbols.slice(-14).join(' '))
    fs.writeFileSync(destination, JSON.stringify({engine,browser:browser.version(),query,build:manifest.commit,
      ...captured, errors},null,2)+'\n', {flag:'wx'})
  } finally {
    await browser.close()
  }
})().catch(e=>{console.error(e.message);process.exitCode=1})
