// Run with node tests/web/early_course.cjs. Exercise the launcher and the real fetch adapter together.
const assert=require('node:assert/strict')
const fs=require('node:fs'), vm=require('node:vm')
const read=f=>fs.readFileSync(require.resolve('../../web/'+f),'utf8')
const tag='g_12345678_1234567890'
const href='https://example.test/touge-run/'
const pathFor=id=>new URL('packs/'+tag+'/course_trk'+id+'.pck',href).href
const shell=read('touge_shell.js')
const section=shell.slice(shell.indexOf('  var fetchOriginal ='),shell.indexOf('  // An invited preview'))
function launch(search,saveData=false,answer=()=>new Response('GDPC'),ready=true) {
  const calls=[], deadlines=new Map()
  const buttons=['macau','harbour','twisk','tokyo','mode','quick','daily','series','settings'].map(launch=>({
    dataset:{launch,zh:launch}, setAttribute(){}, addEventListener(type,handler){this.click=handler}
  }))
  const stub={classList:{add(){},remove(){},toggle(){}},addEventListener(){},removeAttribute(){}}
  const root={...stub,querySelector(){return stub},querySelectorAll(){return buttons},isConnected:true}
  const document={getElementById:()=>root,addEventListener(){}}
  const location=new URL(search,href)
  const window={navigator:{connection:{saveData}},dispatchEvent(){},
    fetch:async (url,opts={})=>{
      calls.push({url:new URL(url instanceof Request?url.url:url,href).href,signal:opts.signal})
      return answer(opts.signal)
    }}
  const globals={window,location,document,navigator:window.navigator,URL,URLSearchParams,Request,Response,Headers,
    Uint8Array,ReadableStream,AbortController,performance,Event,
    setTimeout(fn,ms){deadlines.set(fn,ms);return fn},clearTimeout(fn){deadlines.delete(fn)}}
  const ctx=vm.createContext(globals)
  vm.runInContext(section,ctx)
  vm.runInContext(read('launch.js').replace('__TOUGE_PACK_TAG__',tag),ctx)
  if(ready)window.__tougeStartup.progress(100,100)
  const expire=()=>{
    const active=[...deadlines].filter(([,ms])=>ms===20000)
    assert.equal(active.length,1,'must have one 20s course deadline')
    active[0][0]()
  }
  return {calls,expire,fetch:window.fetch,app:window.__tougeStartup,select:key=>buttons.find(b=>b.dataset.launch===key).click(),
    transfer:(name,state)=>window.__tougePackDownload(name,state)}
}
;(async()=>{
  for (const search of ['','?car=gt','?garage=gt','?track=TRK-01','?daily=1&track=TRK-16',
      '?track=TRK-16&rally=1','?track=TRK-16%2F..','?track=TRK-16%0A','?track=TRK-166','?track=toString']) {
    assert.equal(launch(search).calls.length,0,'unexpected request for '+search)
  }
  assert.equal(launch('?track=TRK-18',true).calls.length,0)
  const waiting=launch('?track=TRK-18',false,undefined,false)
  waiting.app.progress(80,100)
  waiting.app.progress(100,0)
  waiting.app.progress(100,-1)
  assert.equal(waiting.calls.length,0,'course must not compete with the mandatory engine data')
  waiting.app.progress(100,100)
  waiting.app.progress(100,100)
  waiting.app.take('zh')
  assert.deepEqual(waiting.calls.map(c=>c.url),[pathFor(18)])
  const cold=launch('',false,undefined,false)
  cold.select('macau')
  cold.select('harbour')
  assert.equal(cold.calls.length,0)
  cold.app.take('zh') // fallback if the browser never reports the total
  assert.deepEqual(cold.calls.map(c=>c.url),[pathFor(16)])
  const cancelled=launch('',false,undefined,false)
  cancelled.select('macau')
  cancelled.select('settings')
  cancelled.app.progress(100,100)
  cancelled.app.take('zh')
  assert.equal(cancelled.calls.length,0)
  const stale=launch('?track=TRK-16',false,undefined,false)
  stale.app.fail()
  stale.app.progress(100,100)
  assert.equal(stale.calls.length,0)
  const idle=launch('?lang=zh')
  idle.app.take('zh')
  for (const k of ['quick','mode','settings','daily','series'])idle.select(k)
  assert.equal(idle.calls.length,0)
  const menu=fs.readFileSync(require.resolve('../../game/scripts/ui/menu.gd'),'utf8')
  const routes=JSON.parse(menu.match(/^const SPECIAL_LAUNCH := (.+)$/m)[1])
  for(const [key,track] of Object.entries(routes)) {
    const id=track.slice(4)
    for (const direct of [false,true]) {
      const run=launch(direct?'?track=TRK-'+id+'&dir=rev':'?lang=zh')
      if (!direct) { run.select(key);run.select(key) }
      const expected=pathFor(id)
      assert.deepEqual(run.calls.map(c=>c.url),[expected],'one request after selection')
      assert.equal(run.app.take('zh'),direct?'':key)
      const request=expected.replace('example.test/','example.test:443/')
      const response=await run.fetch(request,{method:'GET'})
      assert.equal(await response.text(),'GDPC')
      assert.equal(run.calls.length,1,'the game must use the selected response')
      await run.fetch(request,{method:'GET'})
      assert.equal(run.calls.length,2,'a retry must start a new request')
    }
  }
  const object=launch('?track=TRK-16')
  const consumer=new AbortController()
  await object.fetch(new Request(pathFor(16),{signal:consumer.signal}))
  assert.equal(object.calls.length,1,'same unmodified Request should share the selected download')
  const emptyInit=launch('?track=TRK-17')
  await emptyInit.fetch(new Request(pathFor(17)),{})
  assert.equal(emptyInit.calls.length,1,'empty RequestInit does not alter a Request')
  consumer.abort()
  assert(object.calls[0].signal.aborted)
  const excluded=launch('?track=TRK-16')
  for(const options of [{headers:{Range:'bytes=0-400'}},{cache:'reload'},{credentials:'omit'}])
    await excluded.fetch(pathFor(16),options)
  await excluded.fetch(pathFor(16),{method:'GET',headers:[['Accept-Encoding','gzip, deflate']],body:null})
  assert.equal(excluded.calls.length,4,'only the complete game request may claim a response')
  const blocked=signal=>new Promise((resolve,reject)=>signal.addEventListener('abort',()=>reject(signal.reason)))
  // The launcher has started a request. START takes ownership before
  // headers arrive, then the player cancels on the loading card.
  for(const direct of [false,true]){
    let attempt=0
    const acquired=launch(direct?'?track=TRK-17':'?lang=zh',false,
      signal=>attempt++===0?blocked(signal):new Response('fresh'))
    if(!direct)acquired.select('twisk')
    assert.equal(acquired.app.take('zh'),direct?'':'twisk')
    acquired.transfer('course_trk17','begin')
    const waiting=acquired.fetch(pathFor(17),{method:'GET',headers:[],body:null})
    assert.equal(acquired.calls.length,1,'START must claim the early fetch, not duplicate it')
    const original=acquired.calls[0].signal
    assert(!original.aborted)
    acquired.transfer('course_trk17','cancel')
    acquired.app.mark('pack_cancelled')
    assert(original.aborted,'returning to the menu must cancel a claimed, headerless response')
    await assert.rejects(waiting,{name:'AbortError'})
    assert.equal(acquired.calls.length,1,'cancellation must not fetch again')
    acquired.transfer('course_trk17','begin')
    const again=await acquired.fetch(pathFor(17))
    assert.equal(await again.text(),'fresh')
    acquired.transfer('course_trk17','done')
    assert.equal(acquired.calls.length,2)
    assert(!acquired.calls[1].signal.aborted)
  }
  const unclaimed=launch('?track=TRK-15',false,s=>s?blocked(s):new Response('new'))
  unclaimed.expire()
  assert(unclaimed.calls[0].signal.aborted)
  assert.equal(await (await unclaimed.fetch(pathFor(15))).text(),'new')
  const active=launch('?track=TRK-18',false,blocked)
  const requested=active.fetch(pathFor(18))
  active.expire()
  await assert.rejects(requested,{name:'AbortError'})
  const changed=launch('')
  changed.select('macau')
  changed.select('tokyo')
  assert(changed.calls[0].signal.aborted)
  assert(!changed.calls[1].signal.aborted)
  changed.select('settings')
  assert(changed.calls[1].signal.aborted)
  for(const stage of ['pack_error','pack_cancelled','packs','failed']) {
    const run=launch('?track=TRK-18')
    if(stage==='failed') run.app.fail()
    else run.app.mark(stage)
    assert(run.calls[0].signal.aborted,stage)
    await run.fetch(pathFor(18))
    assert.equal(run.calls.length,2)
  }
  // A later course has no launcher reservation. Cancelling a results
  // transition must also stop the transfer when there are no headers yet.
  const later=launch('?lang=zh',true,blocked)
  later.transfer('course_trk18','begin')
  assert.equal(later.calls.length,0,'arming the overlay must not fetch or prefetch')
  const pending=later.fetch(pathFor(18),{method:'GET',headers:[],body:null})
  later.transfer('course_trk18','cancel')
  assert(later.calls[0].signal.aborted)
  await assert.rejects(pending,e=>e.name==='AbortError')

  const loading=launch('?lang=zh')
  const pack=pathFor(17)
  loading.transfer('course_trk17','begin')
  for(const [url,init] of [
    [pathFor(18)], [pack.replace('example.test','other.test')], [pack.replace(tag,'g_1234_42')],
    [pack,{headers:{Range:'bytes=0-500'}}], [pack,{method:'HEAD'}], [pack,{cache:'reload'}]
  ])await loading.fetch(url,init)
  await loading.fetch(new Request(pack))
  await loading.fetch(pack)
  loading.transfer('course_trk17','cancel')
  assert.deepEqual(loading.calls.map(c=>!!c.signal?.aborted),[false,false,false,false,false,false,true,false])
  loading.transfer('course_trk17','begin')
  const retry=await loading.fetch(pack,{method:'GET'})
  assert.equal(await retry.text(),'GDPC')
  loading.transfer('course_trk17','done')
  loading.transfer('course_trk17','cancel')
  assert(!loading.calls.at(-1).signal.aborted,'later actions never abort a completed download')
  const upstream=new AbortController()
  loading.transfer('city','begin')
  await loading.fetch(pack.replace('course_trk17','city'),{signal:upstream.signal})
  upstream.abort()
  assert(loading.calls.at(-1).signal.aborted,'keep the request owner signal')
  loading.transfer('city','cancel')
  const early=launch('?track=TRK-17')
  early.transfer('course_trk17','begin')
  await early.fetch(pack)
  early.transfer('course_trk17','done')
  early.app.mark('packs')
  assert.equal(early.calls.length,1,'do not fetch again for the overlay')
  const scoped=launch('?track=TRK-15')
  await scoped.fetch(pathFor(15).replace(tag,'g_12345678_0000'))
  await scoped.fetch(pathFor(15).replace('example.test','other.test'))
  await scoped.fetch(pathFor(15),{method:'HEAD'})
  await scoped.fetch(pathFor(15))
  assert.equal(scoped.calls.length,4,'URL, version, origin and method must match')
  let count=0
  const failure=launch('?track=TRK-16',false,()=>{
    if(!count++) throw new Error('offline')
    return new Response('GDPC')
  })
  await new Promise(resolve=>setImmediate(resolve))
  await assert.rejects(failure.fetch(pathFor(16)),/offline/)
  assert.equal(await (await failure.fetch(pathFor(16))).text(),'GDPC')
  assert.equal(count,2)
  console.log('PASS menu, deep links, changes, save data, cancellation, 443, version isolation, network failure and retry')
})().catch(e=>{console.error(e);process.exitCode=1})
