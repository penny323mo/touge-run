// Local diagnostic only. Observe shader IDs and timing without changing gameplay.
const {webkit,devices} = require('playwright')
const [base, start='22', time='night', weather='rain', duration='58000'] = process.argv.slice(2)
if (new URL(base).hostname !== '127.0.0.1') throw new Error('Local comparison only')
;(async()=>{
 const browser = await webkit.launch({executablePath:process.env.WK})
 try {
  const viewport={width:844,height:390}
  const p=await browser.newPage({...devices['iPhone 13'],viewport,screen:viewport,deviceScaleFactor:3})
  p.on('console',m=>{if(/LINK|ERROR|SCRIPT ERROR|WARNING:|[Ss]hader.*failed/.test(m.text()))console.log(m.text().slice(0,720))})
  p.on('pageerror',e=>console.log('page error',e.message))
  await p.addInitScript(()=>{
    const gl = WebGL2RenderingContext.prototype
    const shaderSource=gl.shaderSource, attachShader=gl.attachShader, linkProgram=gl.linkProgram
    const shaderInfo=new WeakMap, programs=new WeakMap
    gl.shaderSource=function(s,src) {
      const uniforms=[...new Set(src.match(/m_[a-z_]+\b/g)||[])].filter(u=>u.length>=7).slice(-16)
      const flags=(src.match(/^#define .*?(?:OMNI|SPOT|SHADOW|LIGHTS|USE_INSTANCING|MULTIMESH|UNSHADED).*$/gm)||[]).slice(0,7)
      const known = ['city_horizon','glazing','guia','aggregate','lamp_tint','shop','crown','lamp_positions','span','attack','puddle','markings','street_relief','interior','stain','scrape','tyre','shirt','occlusion','recess','crowd','canopy','glint','upper','wire','step_uv']
      shaderInfo.set(s,[src.length,known.filter(k=>src.includes('m_'+k)).join(','),flags.filter(f=>/DISABLE_LIGHT|USE_INSTANCING/.test(f)).join('|'),uniforms.join(',')])
      return shaderSource.apply(this,arguments)
    }
    gl.attachShader=function(prog,s) {
      const shaders=programs.get(prog)||[]
      shaders.push(shaderInfo.get(s));programs.set(prog,shaders)
      return attachShader.apply(this,arguments)
    }
    gl.linkProgram=function(prog) {
      let r=window.__tougeRun?.race
      const info=programs.get(prog)
      if(r && r.phase==='RUNNING'&&r.time_ms>0) console.log('LINK',r.time_ms,r.progress,JSON.stringify(info))
      else if(info?.some(row=>row?.[1]?.includes('city_horizon'))) console.log('PRELINK',JSON.stringify(info))
      return linkProgram.apply(this,arguments)
    }
  })
  await p.goto(base+'?track=TRK-15&car=gt&lang=zh&auto=1&ghost=0'+(start==='grid'?'':'&s='+start)+'&time='+time+'&weather='+weather,{waitUntil:'domcontentloaded'})
  await p.waitForFunction(limit=>window.__tougeRun?.race.time_ms>limit,Number(duration),{timeout:110000})
  console.log(await p.evaluate(()=>window.__tougeRun.race.progress))
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
