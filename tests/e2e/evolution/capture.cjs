// Take the canvas and a digital copy of the game's own Web Audio output.
// No microphone, system audio, additional effects, gain or normalisation.
const fs = require('node:fs')
async function arm(page) {
  await page.addInitScript(() => {
    const original = AudioNode.prototype.connect
    AudioNode.prototype.connect = function (dest, ...options) {
      const ret = original.call(this, dest, ...options)
      if (dest === this.context.destination && !window.gameAudio) {
        const port = this.context.createMediaStreamDestination()
        original.call(this, port)
        window.gameAudio = port
      }
      return ret
    }
  })
}
async function start(page) {
  await page.evaluate(async () => {
    const port = window.gameAudio
    if (port.context.state !== 'running') await port.context.resume()
    const stream = document.querySelector('canvas').captureStream(30)
    for (const tr of port.stream.getAudioTracks()) stream.addTrack(tr)
    const chunks = [],
      samples = []
    const rec = new MediaRecorder(stream, {
      mimeType: 'video/webm;codecs=vp8,opus',
      videoBitsPerSecond: 6800000,
      audioBitsPerSecond: 160000,
    })
    rec.ondataavailable = (evt) => chunks.push(evt.data)
    const start = performance.now()
    rec.start(500)
    const id = setInterval(() => {
      const x = window.__tougeRun,
        t = x.telemetry
      samples.push({
        ms: x.race.time_ms,
        wall: Math.round(performance.now() - start),
        s: x.run.progress,
        input: x.input,
        speed: t.speed_kmh,
        slip: t.slip_angle_deg,
        drift: t.drift_state,
        hits: t.wall_hits,
        weather: x.weather,
        fx: x.tyre_fx,
        exit: x.corner_exit || null,
        versus: x.versus,
        traffic: x.traffic,
        nearby: x.nearby,
        phase: x.race.phase,
        series: x.series,
      })
    }, 75)
    window.stopCapture = () =>
      new Promise((resolve) => {
        clearInterval(id)
        rec.onstop = () => {
          const reader = new FileReader()
          reader.onload = () =>
            resolve({
              data: reader.result.split(',')[1],
              samples,
              state: port.context.state,
              build: window.__tougeRun.build,
            })
          reader.readAsDataURL(new Blob(chunks, { type: 'video/webm' }))
        }
        rec.stop()
      })
  })
}
async function save(page, prefix, query, errors) {
  const report = await page.evaluate(() => window.stopCapture())
  const data = Buffer.from(report.data, 'base64')
  delete report.data
  report.query = String(query)
  report.errors = errors
  fs.writeFileSync(prefix + '.webm', data)
  fs.writeFileSync(prefix + '.json', JSON.stringify(report, null, 1))
  return { report, data }
}
module.exports = { arm, start, save }
