// Caption strips only. These are placed above, never over, the actual game captures.
const {chromium}=require('playwright')
const path=require('node:path')
const fs=require('node:fs')
const source=process.env.HARBOUR_PLAN||path.join(__dirname,'locations.json')
const {editions,district}=JSON.parse(fs.readFileSync(source,'utf8'))
if(!['尖東海旁','梳士巴利道','澳門東望洋'].includes(district)||!editions.every(s=>/^R[0-9]+$/.test(s)))throw Error('Invalid labels')
;(async()=>{
  const browser=await chromium.launch({channel:'chromium'})
  try {
    const p=await browser.newPage({viewport:{width:844,height:50}})
    for(const [id,edition,name,colour] of [['before',editions[0],'更新前','#ffa35d'],['after',editions[1],'更新後','#6ef3c9']]) {
      await p.setContent('<html lang="zh-HK"><style>*{box-sizing:border-box}body{font:600 20px/1 "PingFang HK",sans-serif;display:flex;align-items:center;gap:16px;margin:0;padding:0 22px;border-left:7px solid '+colour+';background:#091321;color:#fafafa}b{color:'+colour+';font:bold 20px SFMono-Regular,monospace}div{margin-left:auto;color:#c0cbda;letter-spacing:.04em;font:500 16px "PingFang HK",sans-serif}</style><b>'+edition+'</b><span>'+name+'</span><div>'+district+'　／　雨夜　 ·　CONCEPT GT　 ·　自動駕駛</div></html>')
      await p.screenshot({path:path.join(process.argv[2],id+'-bar.png')})
    }
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
