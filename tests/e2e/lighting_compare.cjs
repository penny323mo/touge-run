// node tests/e2e/lighting_compare.cjs BEFORE_DIR AFTER_DIR compare.html
// Refuse mismatched captures before embedding the original WebKit screenshots.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const [before, after, output] = process.argv.slice(2);
assert(before && after && output, 'expected two lighting_views directories and an output HTML file');

const views = [
  ['coast', '日光', 'COAST HIGHWAY', '放大後比較輪輻、車門弧面同後輪下方嘅陰影。'],
  ['wet', '夜雨', 'DOWNTOWN DUSK', '比較櫥窗、車身倒影同輪胎附近嘅濕地反光。'],
  ['tunnel', '隧道', 'CEDAR RUN', '留意暖光下嘅輪拱、側裙同車尾暗位。'],
  ['dusk', '市區', 'DOWNTOWN DUSK', '比較前方幾個街口嘅光暗層次同後窗反光。'],
  ['pass', '山道', 'MOUNTAIN PASS', '比較左邊山脊、山谷薄霧同逆光下嘅車尾。'],
  ['low', '低畫質', 'DOWNTOWN DUSK', '同一個夜雨機位，關閉額外特效後比較輪圈同車漆。'],
];

const releases = [before, after].map(dir => {
  const states = views.map(([id]) => JSON.parse(fs.readFileSync(path.join(dir, id + '.json'))));
  assert(states.every(s => /^[a-f0-9]{64}$/.test(s.sha256) && s.sha256 === states[0].sha256 && s.build === states[0].build),
    'mixed or missing release metadata in ' + dir);
  return states;
});
const pairs = views.map(([id, label, title, hint], i) => {
  const [a, b] = releases.map(states => states[i]);
  for (const key of ['query', 'car', 'track', 'camera', 'quality', 'progress']) {
    assert.deepEqual(a[key], b[key], id + ': mismatched ' + key);
  }
  assert(a.kmh === 0 && b.kmh === 0, id + ': car in motion');
  const params = new URLSearchParams(b.query);
  const play = new URL('https://touge-run-five.vercel.app/');
  for (const key of ['track', 'car', 'time', 'weather', 'lang', 'quality']) {
    if (params.has(key)) play.searchParams.set(key, params.get(key));
  }
  const images = [before, after].map(dir => {
    const jpg = fs.readFileSync(path.join(dir, id + '.jpg'));
    assert(jpg.readUInt16BE(0) === 0xffd8 && jpg.readUInt16BE(jpg.length - 2) === 0xffd9, id + ': incomplete JPEG');
    return 'data:image/jpeg;base64,' + jpg.toString('base64');
  });
  return { label, title, hint, images, play: play.href, track: b.track, metres: params.get('s'), orbit: params.get('orbit') || '0' };
});
const template = fs.readFileSync(path.join(__dirname, 'lighting_compare.html'), 'utf8');
const versions = releases.map(states => states[0].sha256.slice(0, 8)).join(' → ');
fs.writeFileSync(output, template.replace('VERSIONS', versions).replace('/*PAIRS*/[]', JSON.stringify(pairs).replaceAll('<', '\\u003c')));
console.log(versions, 'verified ' + pairs.length + ' matched pairs');
