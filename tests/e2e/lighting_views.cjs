// node tests/e2e/lighting_views.cjs URL OUTPUT_DIR [scene ...]
// Hold the GT at a known road distance. Compare identical viewpoints across
// releases, independently of the moving lap sampled by phone_pacing.cjs.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { webkit, devices } = require('playwright');

const scenes = {
  coast:  ['06', 'day',   'clear',  70, 48],
  dusk:   ['04', 'dusk',  'clear',  72,  0],
  wet:    ['04', 'night', 'rain',   65, 36],
  tunnel: ['13', 'night', 'rain',  643, 32],
  pass:   ['01', 'dusk',  'clear',  90,  0],
  low:    ['04', 'night', 'rain',   65, 36, 'low'],
};

async function run() {
  const [base, output, ...only] = process.argv.slice(2);
  assert(base && output && only.every(name => Object.hasOwn(scenes, name)), 'expected URL, output directory and optional scene names');
  const manifest = await (await fetch(new URL('BUILD_MANIFEST.json', base))).json();
  fs.mkdirSync(output, { recursive: true });
  const browser = await webkit.launch();
  try {
    const viewport = { width: 844, height: 390 };
    const page = await browser.newPage({ ...devices['iPhone 13'], viewport, screen: viewport, deviceScaleFactor: 3 });
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', msg => {
      if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(msg.text())) errors.push(msg.text().slice(0, 200));
    });
    for (const name of only.length ? only : Object.keys(scenes)) {
      const [id, time, weather, metres, orbit, quality] = scenes[name];
      const track = 'TRK-' + id;
      const url = new URL(base);
      url.search = new URLSearchParams({ track, time, weather, car: 'gt', ghost: 0, lang: 'zh', auto: 1, autohold: 30, s: metres });
      if (orbit) url.searchParams.set('orbit', orbit);
      if (quality) url.searchParams.set('quality', quality);
      await page.goto(url.href, { waitUntil: 'domcontentloaded', timeout: 90000 });
      await page.waitForFunction(() => {
        const s = window.__tougeRun;
        return s?.race.phase === 'RUNNING' && s.race.time_ms >= 1600 && !s.paused && !document.querySelector('#launch');
      }, null, { timeout: 90000 });
      const state = await page.evaluate(() => {
        const s = window.__tougeRun;
        return { build: s.build.built_utc, track: s.track, car: s.car, ms: s.race.time_ms, kmh: s.telemetry.speed_kmh,
          progress: s.run.progress, camera: s.camera, weather: s.weather, quality: s.quality };
      });
      assert.equal(state.build, manifest.built_utc);
      assert.equal(state.track, track);
      assert.equal(state.car, 'gt');
      assert.equal(state.weather.sheltered, name === 'tunnel');
      assert.equal(state.weather.rain, weather === 'rain' && name !== 'tunnel' && quality !== 'low');
      assert(state.ms < 30000 && Math.abs(state.kmh) < 1, name + ': car moved during hold ' + state.kmh);
      if (quality === 'low') assert.equal(state.quality.fx, false);
      await page.screenshot({ path: path.join(output, name + '.jpg'), quality: 98, scale: 'css' });
      assert.deepEqual(errors, []);
      fs.writeFileSync(path.join(output, name + '.json'), JSON.stringify({ ...state, sha256: manifest.build_sha256, query: url.search }, null, 2));
      console.log(name, state.build, state.progress, state.kmh);
    }
  } finally {
    await browser.close();
  }
}
run().catch(e => { console.error(e); process.exitCode = 1; });
