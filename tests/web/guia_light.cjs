// Use the published DOM, unmodified screenshots and normal touch controls.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const {webkit, chromium, devices} = require('playwright')
const [site, out] = process.argv.slice(2)
const shots = ['night-dropoff','night-ground','day-pj','night-pj','bridge-high','reverse-high','policeBlue','starPodMoon']
const url = new URL('light.html',site)
fs.mkdirSync(out,{recursive:true})

async function run(engine) {
  const wk=engine==='webkit'
  const browser=await (wk?webkit:chromium).launch(wk?{executablePath:process.env.WK}:{channel:'chromium'})
  const p=await browser.newPage({...devices['iPhone 13'],viewport:{width:390,height:844}})
  const seen=[],errors=[]
  const screenshot=name=>p.screenshot({path:path.join(out,engine+'-'+name+'.png'),scale:'css'})
  p.on('pageerror',e=>errors.push(e.message))
  p.on('response',r=>{if(r.status()>=400)errors.push([new URL(r.url()).pathname,r.status()])})
  const frame=p.locator('#frame'),slider=p.locator('input')
  async function check(i,lang,record=true) {
    const key=shots[i]
    await p.waitForFunction(([key,lang])=>location.hash==='#'+key&&document.documentElement.lang===lang&&
      document.querySelector('#loading').hidden&&Array.from(document.images).every(im=>im.complete&&im.naturalWidth>0),
      [key,lang])
    const row=await p.evaluate(()=>{
      const el=s=>document.querySelector(s)
      const get=id=>el(id).getBoundingClientRect().toJSON()
      const img=id=>[el(id).naturalWidth,el(id).naturalHeight]
      return {h:location.hash,title:el('h1').textContent,lang:document.documentElement.lang,
        meta:el('#meta').textContent,size:img('#new'),before:img('#old'),
        old:get('#old'),now:get('#new'),links:[el('#left').href===el('#old').src,el('#right').href===el('#new').src,
        el('#open').href===el('#new').src,el('#old').src!==el('#new').src],option:el('select').selectedIndex,
        launch:el('#drive').href,over:document.documentElement.scrollWidth-innerWidth,
        film:el('#film').href,archive:el('#archive').href}
    })
    assert.equal(row.option,i)
    const sizes=i<4?[1280,1280]:i<6?[1280,720]:[2532,1170]
    assert.deepEqual(row.size,sizes)
    assert.deepEqual(row.before,sizes)
    assert(row.meta.includes(sizes.join(' × ')))
    assert.deepEqual(row.old,row.now)
    assert(row.now.width>239&&Math.abs(row.now.width*sizes[1]/sizes[0]-row.now.height)<1)
    assert(row.links.every(Boolean))
    assert(row.over<=0,'Horizontal overflow '+JSON.stringify(row))
    assert.equal(row.film,new URL('macau-streets.mp4',site).href)
    assert.equal(row.archive,new URL('streets.html?lang='+lang.slice(0,2),site).href)
    assert.equal(row.launch,new URL('?lang='+lang.slice(0,2)+'&track=TRK-15&car=gt&time='+
      ([2,4,5].includes(i)?'day':'night')+'&weather=clear'+(i===5?'&dir=rev':''),site).href)
    if(record)seen.push(row)
    return row
  }
  try{
    await p.goto(url.href+'#night-dropoff')
    await check(0,'zh-Hant')
    await screenshot('portrait')
    for(const n of [0,100,50]){
      await p.locator('[data-value="'+n+'"]').tap()
      assert.equal(Number(await slider.inputValue()),n)
      assert.equal(await frame.getAttribute('data-edge'),String(n!==50))
      assert.equal(await frame.evaluate(f=>f.style.getPropertyValue('--split')),n+'%')
      assert.equal(await p.locator('.rule').isVisible(),n===50)
    }
    const f=await slider.boundingBox()
    if(wk){
      await p.touchscreen.tap(f.x+f.width*.8,f.y+f.height*.5)
    }else{
      const cd=await p.context().newCDPSession(p)
      const touch=(type,...touchPoints)=>cd.send('Input.dispatchTouchEvent',{type,touchPoints})
      const at=x=>({x:f.x+f.width*x,y:f.y+f.height*.5,id:1})
      await touch('touchStart',at(.5))
      for(let x=.53;x<=.811;x+=.03)await touch('touchMove',at(x))
      await touch('touchEnd')
    }
    const moved=Number(await slider.inputValue())
    assert(moved>=75&&moved<=85,'Slider value '+moved)
    assert.equal(await p.evaluate(()=>scrollY),0)
    await p.locator('[data-value="50"]').tap()
    await p.locator('#next').tap()
    await check(1,'zh-Hant')
    for(let i=2;i<shots.length;i++){
      await p.locator('select').selectOption(String(i))
      await check(i,'zh-Hant')
    }
    await p.locator('#next').tap()
    await check(0,'zh-Hant',false)
    await p.locator('#back').tap()
    await check(7,'zh-Hant',false)
    await p.locator('#language').tap()
    await check(7,'en')
    await p.setViewportSize({width:844,height:390})
    await check(7,'en',false)
    await screenshot('landscape')
    for(let i=6;i>=0;i--){
      await p.locator('#back').tap()
      await check(i,'en')
    }
    await p.reload()
    await check(0,'en',false)
    await p.setViewportSize({width:320,height:650})
    await check(0,'en',false)
    assert.equal(seen.length,16)
    assert.deepEqual(errors,[])
    console.log(engine,seen.length,'views',moved,'percent',errors.length,'errors')
    fs.writeFileSync(path.join(out,engine+'.json'),JSON.stringify({engine,moved,seen,errors},null,2)+'\n')
  }catch(e){
    await screenshot('failure').catch(()=>{})
    throw e
  }finally{await browser.close()}
}
run('webkit').then(()=>run('chromium')).catch(e=>{console.error(e);process.exitCode=1})
