/* Structural checks for the fixed R28 archive. No browser, network or user profile. */
'use strict'
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')

const root = process.argv[2]
const source = page => fs.readFileSync(path.join(root, page), 'utf8')
const previous = process.argv[3]
const files = fs.readdirSync(root, { recursive: true }).map(String)
assert.ok(!files.some(file => /[.](mp4|mov|webm)$/i.test(file)), 'movie file remained')
if (process.argv[4] !== '--pages-only') {
  const manifest = JSON.parse(source('BUILD_MANIFEST.json'))
  const runtime = JSON.parse(source('index.html').match(/"executable":("[^"]+")/)[1])
  assert.notEqual(runtime, manifest.previous_runtime)
  assert.ok(manifest.r28_gallery, 'missing stills archive')
  assert.equal(manifest.archive_sha256, manifest.r28_gallery.archive_sha256)
  const tags = [runtime, manifest.previous_runtime].sort()
  for (const suffix of ['.wasm', '.js', '.pck', '.icon.png', '.apple-touch-icon.png']) {
    for (const tag of tags) assert.ok(files.includes(tag + suffix), 'missing ' + tag + suffix)
  }
  const builds = [...new Set(files.flatMap(file => file.match(/(?:^|\/)(g_[a-f0-9]+_\d+)(?:\/|\.)/)?.[1] || []))]
  assert.deepEqual(builds.sort(), tags)
  for (const tag of tags) {
    const pack = 'packs/' + tag + '/'
    for (const name of Object.keys(JSON.parse(source(pack + 'packs.json')))) {
      assert.ok(files.includes(pack + name + '.pck'), 'missing ' + tag + ' ' + name)
    }
  }
}
const pages = fs.readdirSync(root).filter(x => x.endsWith('.html') && x !== 'index.html')
assert.equal(pages.length, 12)
for (const page of pages) {
  const html = source(page)
  if (previous) {
    const old = fs.readFileSync(path.join(previous, page), 'utf8')
    const pictures = text => [...text.matchAll(/(?:light|reflections|streets|passes|sunset|views|guia)\/[a-f0-9]{20}\.(?:jpg|png|webp)/g)]
      .map(m => m[0]).sort()
    assert.deepEqual([...new Set(pictures(html))], [...new Set(pictures(old))], 'missing pictures ' + page)
  }
  assert.doesNotMatch(html, /[.]mp4\b|<video\b|\bMP4\b|download=|下載影片|實錄|播放|行車片|影片|連原聲/i, page)
  const ids = [...html.matchAll(/\bid="([\w-]+)"/g)].map(m => m[1])
  assert.equal(ids.length, new Set(ids).size, 'duplicate id ' + page)
  for (const [, tag, code] of html.matchAll(/<script([^>]*)>([\s\S]*?)<\/script>/g)) {
    if (tag.includes('application/json')) {
      JSON.parse(code)
      continue
    }
    new vm.Script(code, { filename: page })
    for (const [, id] of code.matchAll(/(?:byId|el|document.getElementById)\(['"]([\w-]+)['"]\)/g)) {
      assert.ok(ids.includes(id), page + ' refers to missing node #' + id)
    }
  }
}
const lap = source('lap.html')
for (const pair of ['day|clear', 'dusk|clear', 'night|rain']) {
  const [hour, weather] = pair.split('|')
  assert.ok(lap.includes('track=TRK-15&amp;car=gt&amp;time=' + hour + '&amp;weather=' + weather + '"'))
}
assert.equal([...lap.matchAll(/&amp;s=\d+&amp;ghost=0"/g)].length, 7)
assert.equal([...source('drive.html').matchAll(/"poster":"views\//g)].length, 7)
assert.equal([...source('pass.html').matchAll(/"images":\[/g)].length, 4)
for (const page of ['guia.html', 'mandarin.html']) {
  assert.equal([...source(page).matchAll(/"images":\[/g)].length, 8)
}
assert.ok(source('reflections.html').includes("$('crop').onclick=()=>setLens(true)"))
assert.ok(source('streets.html').includes("byId('ground')"))
console.log('R28_GALLERIES_OK', pages.length, 'pages')
