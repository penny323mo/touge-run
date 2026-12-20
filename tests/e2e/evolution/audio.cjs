// Record the local game's Web Audio output only. No system-output or microphone capture.
const { webkit, devices } = require('playwright'),
  fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const [base, dir] = process.argv.slice(2),
  viewport = { width: 844, height: 390 }
if (!['localhost', '127.0.0.1'].includes(new URL(process.argv[2]).hostname)) throw Error('Local game only')
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const browser = await webkit.launch()
  try {
    const p = await browser.newPage({
      ...devices['iPhone 13'],
      viewport,
      screen: viewport,
      deviceScaleFactor: 3,
    })
    const errors = []
    p.on('pageerror', (e) => errors.push(e.message))
    await p.addInitScript(() => {
      const fn = AudioNode.prototype.connect
      window.audioProbe = { channels: [], rate: 0, armed: false }
      AudioNode.prototype.connect = function (target, ...args) {
        const r = fn.call(this, target, ...args),
          cap = window.audioProbe
        if (target === this.context.destination && !cap.tap) {
          const ctx = this.context
          cap.ctx = ctx
          cap.rate = ctx.sampleRate
          cap.tap = ctx.createScriptProcessor(1024, 2, 1)
          cap.tap.onaudioprocess = (e) => {
            if (cap.armed && cap.channels.length < 660) {
              const input = e.inputBuffer.getChannelData(0),
                right = e.inputBuffer.getChannelData(1)
              const samples = new Int16Array(input.length)
              for (let i = 0; i < input.length; i++)
                samples[i] = Math.round(32767 * Math.max(-1, Math.min(1, (input[i] + right[i]) / 2)))
              cap.channels.push(samples)
            }
          }
          fn.call(this, cap.tap)
          fn.call(cap.tap, ctx.destination)
        }
        return r
      }
    })
    await p.goto(base + '?lang=zh&track=TRK-06&car=gt&time=day&s=15&ghost=0', {
      waitUntil: 'domcontentloaded',
      timeout: 80000,
    })
    await p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 60000 },
    )
    await p.touchscreen.tap(408, 120)
    await p.evaluate(async () => {
      const cap = window.audioProbe
      if (cap.ctx && cap.ctx.state !== 'running') await cap.ctx.resume()
      cap.armed = true
      window.events = []
      window.capture = setInterval(() => {
        const s = window.__tougeRun
        window.events.push([
          Math.round(((cap.channels.length * 1024) / cap.rate) * 1000),
          s.telemetry.speed_kmh,
          s.input.throttle,
          s.telemetry.drift_state,
          s.telemetry.wall_hits,
          s.tyre_fx.skid,
        ])
      }, 100)
    })
    await p.waitForTimeout(780)
    await p.keyboard.down('ArrowUp')
    await p.waitForTimeout(2750)
    await p.keyboard.down('ArrowRight')
    await p.keyboard.down('Space')
    await p.waitForTimeout(380)
    await p.keyboard.up('Space')
    await p.keyboard.up('ArrowRight')
    await p.waitForTimeout(1450)
    await p.keyboard.up('ArrowUp')
    await p.waitForTimeout(840)
    await p.keyboard.down('ArrowDown')
    await p.waitForTimeout(980)
    await p.keyboard.up('ArrowDown')
    await p.waitForTimeout(660)
    const result = await p.evaluate(() => {
      const cap = window.audioProbe
      cap.armed = false
      clearInterval(window.capture)
      let bytes = ''
      for (const a of cap.channels) bytes += String.fromCharCode(...new Uint8Array(a.buffer))
      return { state: cap.ctx?.state, rate: cap.rate, events: window.events, bytes: btoa(bytes) }
    })
    assert(result.rate > 0 && result.bytes.length > 1000, 'No audio stream captured')
    const pcm = Buffer.from(result.bytes, 'base64')
    delete result.bytes
    let peak = 0,
      clips = 0
    result.bins = []
    for (let j = 0; j < pcm.length; j += result.rate / 5) {
      let sum = 0,
        n = 0,
        hi = 0
      for (let k = j; k < Math.min(j + result.rate / 5, pcm.length); k += 2) {
        const s = Math.abs(pcm.readInt16LE(k) / 32768)
        hi = Math.max(s, hi)
        if (s > 0.999) clips++
        sum += s * s
        n++
      }
      result.bins.push([Math.round((j / result.rate) * 500), +Math.sqrt(sum / n).toFixed(4), +hi.toFixed(4)])
      peak = Math.max(hi, peak)
    }
    result.peak = peak
    result.hardClipped = clips
    result.errors = errors
    fs.writeFileSync(path.join(dir, 'mix.json'), JSON.stringify(result, null, 2))
    fs.writeFileSync(path.join(dir, 'mix.pcm'), pcm)
    console.log(
      result.state,
      result.rate,
      peak,
      clips,
      errors.length,
      Math.max(...result.events.map((e) => e[4])),
    )
    assert(peak > 0.001)
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e.message)
  process.exitCode = 1
})
