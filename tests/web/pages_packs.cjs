// Run with node tests/web/pages_packs.cjs. Simulate Fetch's decoded body on a gzip host.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const vm = require('node:vm')
const shell = fs.readFileSync(require.resolve('../../web/touge_shell.js'), 'utf8')
const href = 'https://example.test/touge-run/?lang=zh'
const url = new URL('packs/build/city.pck', href).href
let reply
const window = {fetch: async () => reply}
const start = shell.indexOf('  var fetchOriginal =')
const end = shell.indexOf('  // An invited preview', start)
assert(start >= 0 && end > start)
vm.runInNewContext(shell.slice(start, end), {window, location:{href}, URL, Request, Response, Headers})
;(async () => {
  reply = new Response('GDPC', {headers:{'content-encoding':'gzip','content-length':'24'}})
  for (const other of [url.replace('city.pck','packs.json'),url.replace('example.test','other.test')])
    assert.equal(await window.fetch(other),reply)
  const pack = await window.fetch(url.replace("example.test","example.test:443"))
  assert.equal(await pack.text(),'GDPC')
  for (const h of ['content-length','content-encoding']) assert(!pack.headers.has(h))
  reply = new Response('GDPC')
  assert.equal(await window.fetch(url), reply)
  reply = new Response('missing',{status:404,headers:{'content-encoding':'gzip'}})
  assert.equal(await window.fetch(url), reply)
  console.log('PASS compressed pack, identity pack, 404, JSON and unrelated origin')
})().catch(error => { console.error(error); process.exitCode = 1 })
