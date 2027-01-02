// Generate captions only. They sit in the 60 px above each 1584 x 732 game frame.
const {chromium} = require('playwright')
const path = require('node:path')
const fs = require('node:fs')
const dest = process.argv[2]
const plan = JSON.parse(fs.readFileSync(process.argv[3],'utf8'))
const sections = plan.motion
const editions = plan.editions
if(!['尖東海旁','梳士巴利道','澳門東望洋'].includes(plan.district))throw Error('Invalid district')
if(!Array.isArray(sections)||![3,5].includes(sections.length)||sections.some(({title})=>typeof title!=='string'||title.length>48||/[<>&]/.test(title)))throw Error('Invalid locations')
if(editions.length!==2||!editions.every(v=>/^R[0-9]+$/.test(v)))throw Error('Invalid editions')
;(async()=>{
  const browser = await chromium.launch({channel:'chromium'})
  try {
    const p = await browser.newPage({viewport:{width:1584,height:60}})
    for (const [id,edition,label,accent] of [
      ['a',editions[0],'更新前','#ffba74'],['b',editions[1],'更新後','#72e7c2']
    ]) {
      for(const [i,{title}] of sections.entries()) {
        const file = path.join(dest,id+i+'.png')
        if(fs.existsSync(file)) throw Error('Refuse existing caption')
        await p.setContent(`<!DOCTYPE html><html lang="zh-HK"><meta charset="utf-8"><style>
          body{margin:0;height:60px;padding:0 34px;display:flex;align-items:center;gap:24px;background:#08131c;color:#e7edf3;
            border-left:10px solid ${accent};font:600 30px/1 "PingFang HK",sans-serif}
          b{font:bold 30px SFMono-Regular,monospace;color:${accent}}small{font:500 24px "PingFang HK",sans-serif;color:#bdcbd5}
          div{margin-left:auto}span{letter-spacing:.07em}i{font-style:normal;color:#526675}
          </style><b>${edition}</b><span>${label}</span><i>/</i><span>${title}</span>
          <div><small>${plan.district}　·　CONCEPT GT　·　自動駕駛</small></div><b>0${i+1} / 0${sections.length}</b></html>`)
        await p.screenshot({path:file})
      }
    }
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
