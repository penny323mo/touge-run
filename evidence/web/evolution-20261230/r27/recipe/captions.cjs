// Only the caption strip. All driving pixels come from the two MP4 sources.
const {chromium}=require('playwright')
const path=require('node:path')
const destination=process.argv[2]
;(async()=>{
  const browser=await chromium.launch({channel:'chromium'})
  try{
    const p=await browser.newPage({viewport:{width:1920,height:80},deviceScaleFactor:1})
    for(const [hour,name] of [['day','日間'],['night','夜間']]){
      await p.setContent(`<!doctype html><html lang="zh-Hant"><meta charset="utf-8"><style>
      *{box-sizing:border-box}body{margin:0;width:1920px;height:80px;color:white;background:#10151a;
      font:600 29px/1.1 -apple-system,BlinkMacSystemFont,"PingFang TC",sans-serif;letter-spacing:1px;
      display:grid;grid-template-columns:1fr auto 1fr;align-items:center;padding:0 32px}
      b{font-size:31px;font-variant-numeric:tabular-nums;letter-spacing:2px}
      .last{text-align:right}span{color:#ffce66;margin:0 12px}
      section{color:#cad4de;font-size:26px}em{font-style:normal;font-size:24px;color:#9babb8;margin-left:18px}
      </style><body>
      <div><b>R26</b><span>舊版</span>BEFORE</div>
      <section>成和閣　總統酒店　${name}<em>1,460 – 1,724 m　 ·　下方放大右側街景</em></section>
      <div class="last">AFTER<span>新版</span><b>R27</b></div></body></html>`)
      await p.evaluate(()=>document.fonts.ready)
      await p.screenshot({path:path.join(destination,hour+'-label.png')})
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
