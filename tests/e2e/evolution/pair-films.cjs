// A presentation copy only. Top is the preserved original. Bottom is the
// candidate with its own stereo sound. Never use this movie for benchmarking.
// Each clip is a single uninterrupted stretch at real speed. The independent
// race clocks remain in the picture. FFmpeg does not interpolate motion.
const { execFileSync } = require('node:child_process')
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict')
const { createHash } = require('node:crypto')
const [oldRoot, newRoot, out] = process.argv.slice(2)
const previous = path.basename(oldRoot)
assert(['r9', 'baseline'].includes(previous))
const preceding = previous === 'r9'
const ids = ['muscle', 'coupe', 'sedan', 'hyper', 'pod', 'tofu', 'liner']
const read = (p) => JSON.parse(fs.readFileSync(p, 'utf8'))
const hash = (p) => createHash('sha256').update(fs.readFileSync(p)).digest('hex')
const ff = (args) =>
  execFileSync('ffmpeg', ['-nostdin', '-hide_banner', '-v', 'error', ...args], { stdio: 'inherit' })
const sec = (ms) => (ms / 1000).toFixed(3)
const cuts = []
const target = 5150,
  length = 4400,
  fps = 30,
  framesPerCar = (length * fps) / 1000
function shot(root, car) {
  const prefix = path.join(root, 'ride', car)
  const info = read(prefix + '-frame.json'),
    log = read(prefix + '.json')
  const raw = prefix + '.webm',
    manifest = read(path.join(root, 'BUILD_MANIFEST.json'))
  assert.equal(info.version, manifest.build_sha256)
  assert.equal(info.start.build.built_utc, manifest.built_utc)
  assert.equal(log.build.built_utc, manifest.built_utc)
  assert.equal(info.start.car, car)
  assert.equal(info.query, log.query)
  assert.equal(log.state, 'running')
  assert.deepEqual(log.errors, [])
  assert.deepEqual(info.start.quality, info.end)
  assert.equal(info.start.speed, 0)
  assert.deepEqual(info.start.canvas, [1688, 780])
  assert(log.samples.length >= 70)
  // The driver emits telemetry periodically. Align the independent takes
  // by their typical race-time minus wall-time offset across the recording.
  const offsets = log.samples.map((s) => s.wall - s.ms).sort((a, b) => a - b)
  const cut = target + offsets[Math.floor(offsets.length / 2)]
  const nearby = (t) =>
    log.samples.reduce((best, s) => (Math.abs(s.wall - t) < Math.abs(best.wall - t) ? s : best))
  const sample = (t) => {
    const { ms, wall, s, speed, hits } = nearby(t)
    assert.equal(hits, 0)
    return { ms, wall, progress: s, speed }
  }
  const start = sample(cut),
    end = sample(cut + length)
  assert(cut > 0 && cut + length < log.samples.at(-1).wall)
  assert(start.speed > 5 && end.progress > start.progress)
  const stamps = execFileSync(
    'ffprobe',
    ['-v', 'error', '-select_streams', 'v:0', '-show_entries', 'packet=pts_time', '-of', 'csv=p=0', raw],
    { encoding: 'utf8' },
  )
    .trim()
    .split(/\s+/)
    .map((v) => Math.round(parseFloat(v) * 1000))
  assert(stamps.at(-1) > cut + length + 100)
  const peak = Math.max(
    ...stamps.slice(1).map((v, i) => (v >= cut && stamps[i] < cut + length + 100 ? v - stamps[i] : 0)),
  )
  assert(peak <= 100, car + ' source frame gap: ' + peak + ' ms')
  return {
    info,
    raw,
    receipt: { build: info.version, sha256: hash(raw), firstMs: info.start.ms, cut, peak, start, end },
  }
}
function pair(dir, car) {
  const a = shot(oldRoot, car),
    b = shot(newRoot, car)
  for (const k of ['browser', 'query']) assert.deepEqual(a.info[k], b.info[k], car + ' ' + k)
  for (const k of ['track', 'car', 'weather', 'quality', 'pos', 'camera', 'canvas'])
    assert.deepEqual(a.info.start[k], b.info.start[k], car + ' ' + k)
  const delta = Math.max(...['start', 'end'].map((k) => Math.abs(a.receipt[k].ms - b.receipt[k].ms)))
  assert(delta <= 300, car + ' exceeds one telemetry interval')
  const name = car + '.mkv'
  // Include the next real exposure for sampling the last frame. Trimming
  // to duration before frame-rate conversion cost up to one frame per car.
  const v = (i, t) =>
    '[' + i + ':v]trim=start=' + sec(t) + ':duration=' + sec(length + 100) + ',setpts=PTS-STARTPTS'
  const filter = [
    v(0, a.receipt.cut) + ',pad=iw:ih+8:0:0:black[before]',
    v(1, b.receipt.cut) + '[after]',
    '[before][after]vstack=inputs=2:shortest=1,scale=1266:1176:flags=lanczos,setsar=1,fps=' +
      fps +
      ',trim=end_frame=' +
      framesPerCar +
      ',format=yuv420p[v]',
    '[1:a]atrim=start=' + sec(b.receipt.cut) + ':duration=' + sec(length) + ',asetpts=PTS-STARTPTS[a]',
  ].join(';')
  ff([
    '-threads',
    '2',
    '-i',
    a.raw,
    '-threads',
    '2',
    '-i',
    b.raw,
    '-filter_complex_threads',
    '2',
    '-filter_complex',
    filter,
    '-map',
    '[v]',
    '-map',
    '[a]',
    '-c:v',
    'libx264',
    '-threads',
    '4',
    '-preset',
    'fast',
    '-crf',
    '17',
    '-c:a',
    'pcm_s16le',
    '-ar',
    '48000',
    path.join(dir, name),
  ])
  cuts.push({
    car,
    query: a.info.query,
    position: a.info.start.pos,
    camera: a.info.start.camera,
    browser: a.info.browser,
    quality: a.info.start.quality,
    before: a.receipt,
    after: b.receipt,
    maxObservedDeltaMs: delta,
  })
  console.log(car, a.receipt.cut, b.receipt.cut, delta)
  return "file '" + name + "'"
}
assert(process.env.TMPDIR?.startsWith('/Volumes/Ext/agent-tmp/TougeRun/'))
const temp = fs.mkdtempSync(path.join(process.env.TMPDIR, 'paired-film-'))
fs.mkdirSync(out, { recursive: true })
try {
  const list = ids.map((id) => pair(temp, id))
  const concat = path.join(temp, 'clips.txt')
  fs.writeFileSync(concat, list.join('\n') + '\n')
  const movie = path.join(out, 'before-after.mp4')
  ff([
    '-f',
    'concat',
    '-safe',
    '1',
    '-i',
    concat,
    '-map',
    '0:v:0',
    '-map',
    '0:a:0',
    '-c:v',
    'copy',
    '-c:a',
    'aac',
    '-b:a',
    '192k',
    '-metadata',
    'title=Touge Run   /   上方' + (preceding ? '上次試作' : '舊正式版') + '   ·   下方新版及遊戲原聲',
    '-movflags',
    '+faststart',
    movie,
  ])
  ff(['-xerror', '-i', movie, '-map', '0:v:0', '-map', '0:a:0', '-f', 'null', '-'])
  const { streams } = JSON.parse(
    execFileSync(
      'ffprobe',
      [
        '-v',
        'error',
        '-count_packets',
        '-show_entries',
        'stream=codec_type,duration,nb_read_packets',
        '-of',
        'json',
        movie,
      ],
      { encoding: 'utf8' },
    ),
  )
  assert.deepEqual(
    streams.map((s) => s.codec_type),
    ['video', 'audio'],
  )
  assert.equal(Number(streams[0].nb_read_packets), framesPerCar * ids.length)
  for (const stream of streams)
    assert(Math.abs(Number(stream.duration) * 1000 - ids.length * length) < 2, 'unexpected film duration')
  const summary = {
    top: previous,
    bottom: 'candidate',
    stereo: 'candidate',
    lengthPerCarMs: length,
    framesPerCar,
    method:
      'Independent drives. Trim using median wall minus game time. All conditions retained. Source cadence sampled at 30 Hz. No motion interpolation.',
    sha256: hash(movie),
    cuts,
  }
  fs.writeFileSync(path.join(out, 'before-after.json'), JSON.stringify(summary, null, 2))
} finally {
  fs.rmSync(temp, { recursive: true, force: true })
}
