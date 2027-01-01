// Node 20+. Reproduce small decoded fetch fragments at the same reader used by the Web export.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const shell = fs.readFileSync(require.resolve('../../web/touge_shell.js'), 'utf8')
const href = 'https://example.test/touge-run/?lang=zh'
const url = 'https://example.test:443/touge-run/packs/g_12345678_12345/course_trk16.pck'
const start = shell.indexOf('  var fetchOriginal =')
const end = shell.indexOf('  // An invited preview', start)
assert(start >= 0 && end > start)
const sizes = {course_trk16:15441184, small:24172, car_liner:1222988, course_trk13:1179032}
const window = {__tougeStartup:{sizes}, fetch: async () => reply}
let reply
vm.runInNewContext(shell.slice(start,end), {window,location:{href},URL,Request,Response,Headers,
  Uint8Array,ReadableStream,AbortController,performance})
window.__tougeCourseLoader?.('g_12345678_12345')
const header = {'Content-Encoding':'gzip','Content-Length':'12345','Content-Type':'application/octet-stream'}
const input = Buffer.alloc(sizes.course_trk16)
input.write('GDPC')
for (let i=4;i<input.length;i++) input[i]=(i*31 + Math.floor(i/137)) & 255

async function exercise(parts) {
  let at=0,index=0,largest=0
  reply=new Response(new ReadableStream({
    pull(controller) {
      if (at===input.length) return controller.close()
      const chunk=input.subarray(at,at+parts[index++%parts.length])
      at+=chunk.length
      largest=Math.max(largest,chunk.length)
      controller.enqueue(chunk)
    }
  }),{headers:header})
  const r=await window.fetch(new Request(url))
  assert(!r.headers.has('content-encoding') && !r.headers.has('content-length'))
  assert.equal(r.headers.get('content-type'),header['Content-Type'])
  const reader=r.body.getReader()
  const all=[]
  for (;;) {
    const {done,value}=await reader.read()
    if (done) break
    assert(value.byteLength>0 && value.byteLength<=Math.max(512*1024,largest))
    all.push(value)
  }
  assert(Buffer.concat(all).equals(input),'pack bytes or order changed')
  return all.length
}
;(async()=>{
  const reads=await exercise([16384,32910,16511])
  assert(reads<=64,'15.4 MB fragmented pack still took '+reads+' game reads')
  assert((await exercise([1048576]))<=15,'large browser reads were split')
  await exercise([17,13,0,390019,1152,813294,97,1299])
  for(const [name,version] of [['small',sizes.small],['unknown',21],['car_liner',sizes.car_liner],['course_trk13',sizes.course_trk13]]) {
    reply = new Response(input.subarray(0,version), {headers:header})
    const body=reply.body
    const result=await window.fetch(url.replace('course_trk16',name))
    assert.equal(result.body,body,'unexpected buffering for '+name)
    assert.equal((await result.arrayBuffer()).byteLength,version)
  }
  for(const other of [url.replace('g_12345678','g_22222222'),url.replace('course_','other/course_')]) {
    reply=new Response('GDPC',{headers:header})
    const result=await window.fetch(other)
    assert.equal(result.body,reply.body,'unmatched version or directory')
    assert(!result.headers.has('content-encoding'))
  }
  let readsAhead=0,cancelled=0
  reply = new Response(new ReadableStream({
    pull(c){ ++readsAhead; c.enqueue(new Uint8Array(16384)) },
    cancel(){ cancelled++ }
  }), {headers:header})
  const test=await window.fetch(url)
  const reader=test.body.getReader()
  await reader.read()
  await new Promise(resolve=>setImmediate(resolve))
  assert(readsAhead<=34,'producer outran paused game')
  await reader.cancel()
  assert.equal(cancelled,1)
  // Godot releases its request while waiting on a read. The pending read must settle.
  reply = new Response(new ReadableStream({cancel(){cancelled++}}),{headers:header})
  const pending=await window.fetch(url)
  const waiting=pending.body.getReader().read()
  await pending.abort()
  await pending.abort()
  assert.equal(cancelled,2)
  const outcome=await Promise.race([waiting,new Promise(resolve=>setImmediate(()=>resolve('hung')))])
  assert.equal(outcome.done,true,'engine abort left a locked body stalled')
  // Cancelling the loading card can arrive before the engine frees its
  // response. Stop the actual stream and settle the read exactly once.
  window.__tougePackDownload('course_trk16','begin')
  let interrupted=0
  reply=new Response(new ReadableStream({cancel(){interrupted++}}),{headers:header})
  const download=await window.fetch(url)
  const read=download.body.getReader().read()
  await new Promise(resolve=>setImmediate(resolve))
  window.__tougePackDownload('course_trk16','cancel')
  const stopped=await Promise.race([read,new Promise(resolve=>setImmediate(()=>resolve('hung')))])
  assert.equal(stopped.done,true,'overlay abort did not close a locked stream')
  await download.abort()
  assert.equal(interrupted,1)
  let issued=false
  reply = new Response(new ReadableStream({
    pull(c){
      if (issued) return c.error(new Error('connection dropped'))
      issued=true
      c.enqueue(new Uint8Array(29))
    }
  }), {headers:header})
  await assert.rejects((await window.fetch(url)).arrayBuffer(),/connection dropped/)
  assert.equal((await exercise([16640]))<=64,true,'new retry failed')
  console.log('PASS exact bytes,',reads,'reads, large blocks, partial tail, cancellation, bounded reads, source error and fresh retry')
})().catch(e=>{console.error(e);process.exitCode=1})
