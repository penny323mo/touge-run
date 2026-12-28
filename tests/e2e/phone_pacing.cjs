// Run after a Web export with Playwright available to Node. Pass the game URL,
// followed by "day", "rain", "city" (wet dusk), "night" (wet city) or "tunnel", "sample", "drive" or "lap", and "zh" or "en".
// "day drive" includes the first tight turn, sector split and drift. Use project scratch for TMPDIR.
// WebKit emulates the viewport and controls, not an iPhone GPU or thermal limits.
const assert = require('node:assert/strict');
const { webkit, devices } = require('playwright');

async function run() {
  const [base, scene = 'rain', length = 'sample', lang = 'zh'] = process.argv.slice(2);
  assert(['day', 'rain', 'city', 'night', 'tunnel'].includes(scene) && ['lap', 'drive', 'sample'].includes(length) && ['zh', 'en'].includes(lang));
  const url = new URL(base);
  const city = scene === 'city' || scene === 'night';
  const wet = scene !== 'day';
  url.search = new URLSearchParams({
    track: scene === 'tunnel' ? 'TRK-13' : city ? 'TRK-04' : wet ? 'TRK-07' : 'TRK-01', car: 'gt', auto: '1', ghost: '0',
    lang, time: scene === 'city' ? 'dusk' : wet ? 'night' : 'day', weather: wet ? 'rain' : 'clear'
  });
  if (scene === 'tunnel' && length !== 'lap') url.searchParams.set('s', '576');
  const browser = await webkit.launch();
  try {
    const viewport = { width: 844, height: 390 };
    const page = await browser.newPage({ ...devices['iPhone 13'], viewport, screen: viewport, deviceScaleFactor: 3 });
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', m => {
      if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text())) errors.push(m.text().slice(0, 180));
    });
    await page.addInitScript(() => {
      const gl = WebGL2RenderingContext.prototype;
      for (const name of ['compileShader', 'linkProgram', 'texImage2D', 'texSubImage2D']) {
        const original = gl[name];
        gl[name] = function (...args) {
          if (window.pacing) window.pacing[name].push(Math.round(performance.now() - window.pacing.start));
          return original.apply(this, args);
        };
      }
    });
    await page.goto(url.href, { waitUntil: 'domcontentloaded', timeout: 90000 });
    // A mid-course start skips the countdown and can report RUNNING while
    // the loading card still has the race clock paused for shader warm-up.
    await page.waitForFunction(() => window.__tougeRun?.race?.phase === 'RUNNING' && !window.__tougeRun.paused && !document.querySelector('#launch'),
      null, { timeout: 90000 });
    const report = await page.evaluate(async duration => {
      const start = performance.now();
      const trace = window.pacing = { start, compileShader: [], linkProgram: [], texImage2D: [], texSubImage2D: [] };
      const frames = [];
      let last = start, sawCue = false, sawDrift = false, sawLine = false, sawLift = false;
      let sawCover = false, sawRainReturn = false;
      const initial = window.__tougeRun.quality;
      await new Promise(resolve => {
        function sample() {
          const now = performance.now();
          frames.push([Math.round(now - start), now - last]);
          last = now;
          const state = window.__tougeRun;
          sawCue ||= state.coach.cue.target > 0;
          sawLine ||= state.coach.line === true;
          sawLift ||= state.coach.line_pressure >= 0.4;
          sawDrift ||= state.drift.chain > 0;
          sawCover ||= state.weather.sheltered && !state.weather.rain;
          sawRainReturn ||= sawCover && !state.weather.sheltered && state.weather.rain;
          if (window.__tougeRun.race.phase === 'FINISHED' || now - start >= duration) resolve();
          else requestAnimationFrame(sample);
        }
        requestAnimationFrame(sample);
      });
      const r = window.__tougeRun;
      const times = frames.slice(1).map(f => f[1]).sort((a, b) => a - b);
      const quantile = p => Math.round(times[Math.floor(p * times.length)] * 100) / 100;
      const canvas = document.querySelector('#canvas');
      return {
        builtUtc: r.build.built_utc, track: r.track, phase: r.race.phase, elapsedMs: r.race.time_ms,
        sawCue, sawDrift, sawLine, sawLift, sawCover, sawRainReturn, splits: r.race.splits, sectors: r.race.sectors, valid: r.race.valid,
        canvas: [canvas.width, canvas.height], initial, final: r.quality, frameCount: times.length,
        medianMs: quantile(.5), p95Ms: quantile(.95), p99Ms: quantile(.99), maxMs: times.at(-1),
        stallsOver50Ms: frames.slice(1).filter(f => f[1] > 50), trace
      };
    }, length === 'lap' ? 130000 : length === 'drive' ? 33000 : 22000);
    console.log(JSON.stringify({ ...report, errors }, null, 2));
    assert.deepEqual(errors, []);
    assert.equal(report.track, url.searchParams.get('track'));
    assert.equal(report.phase, length === 'lap' ? 'FINISHED' : 'RUNNING');
    if (length !== 'sample' && !wet) assert(report.sawLine && report.sawLift, 'line responds on the approach to the hairpin');
    if (city) {
      assert(report.sawLine && report.sawCue, 'street lights, guidance and corner board exercised together');
      assert.equal(report.trace.compileShader.length + report.trace.linkProgram.length, 0, 'city shaders ready at GO');
    }
    if (scene === 'tunnel') {
      assert(report.sawCover && report.sawRainReturn, 'drive through the tunnel and emerge into rain');
      assert.equal(report.trace.compileShader.length + report.trace.linkProgram.length, 0, 'tunnel programs ready at GO');
    }
    if (length === 'drive' && !wet) {
      assert(report.sawCue && report.sawDrift && report.splits.length === 1, 'exercise the bend, S1 and drift');
      const uploads = [...report.trace.texImage2D, ...report.trace.texSubImage2D];
      assert.equal(uploads.filter(t => t > 1000 && t < 32000).length, 0, 'cold textures during the drive');
    }
    if (length === 'lap') {
      const [first, second] = report.splits;
      assert.equal(report.valid, false, 'autopilot must never set records');
      assert.deepEqual(report.sectors, {
        times: [first, second - first, report.elapsedMs - second], delta: [], practice: 0
      });
    }
    assert.deepEqual(report.canvas, [2532, 1170]);
    assert(report.initial.render_scale === 1 && report.initial.msaa === 1 && !report.initial.glow && !report.initial.shadows);
    assert(report.frameCount > 100);
    assert.equal(report.trace.linkProgram.filter(t => t < 22000).length, 0, 'cold shader after race start');
    assert.equal(report.trace.compileShader.filter(t => t < 22000).length, 0);
  } finally {
    await browser.close();
  }
}

run().catch(e => { console.error(e.message); process.exitCode = 1; });
