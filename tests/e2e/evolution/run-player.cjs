// Closed-loop single-user test. Steering uses normal touch input. The only
// observations come from published telemetry. No dev start, assisted CPU, save edit or warp.
const fs = require('node:fs'),
  path = require('node:path'),
  assert = require('node:assert/strict'),
  { chromium, devices } = require('playwright')
const viewport = { width: 844, height: 390 }
const [base, dir, choice, courseFile] = process.argv.slice(2)
const capture = require('./capture.cjs')
const invite = choice === 'send' || choice === 'receive'
const weekly = choice === 'weekly'
const guia = choice === 'guia'
const traffic = choice === 'traffic'
const contest = traffic || choice === 'duel'
const before = guia ? courseFile : weekly || invite || contest ? null : choice
const record = !guia && (before || weekly || invite || contest)
const events = []
const guides = weekly ? JSON.parse(fs.readFileSync(courseFile, 'utf8')) : {}
assert(['127.0.0.1', 'localhost'].includes(new URL(base).hostname))
if (before) assert(['127.0.0.1', 'localhost'].includes(new URL(before).hostname))
let road = []
let x = 0,
  z = 0,
  h = 0
const segs = fs
  .readFileSync('game/resources/tracks/trk01.gd', 'utf8')
  .split('const SEGMENTS: Array = [')[1]
  .split('\n]')[0]
  .split('\n')
for (const row of segs) {
  const str = row.match(/\[".*?\]/)?.[0]
  if (!str) continue
  const [kind, r, a] = JSON.parse(str),
    len = kind === 'S' ? r : (r * a * Math.PI) / 180,
    k = kind === 'S' ? 0 : (kind === 'L' ? 1 : -1) / r
  const n = Math.round(len / 2),
    ds = len / n
  for (let j = 0; j < n; j++) {
    road.push({ x, z, h, k })
    x -= Math.sin(h + (ds * k) / 2) * ds
    z -= Math.cos(h + (ds * k) / 2) * ds
    h += ds * k
  }
}
const clamp = (x, min, max) => Math.max(min, Math.min(max, x)),
  wrap = (x) => Math.atan2(Math.sin(x), Math.cos(x))
;(async () => {
  fs.mkdirSync(dir, { recursive: true })
  const options = {
    ...devices['iPhone 13'],
    viewport,
    screen: viewport,
    deviceScaleFactor: 3,
    ...(record ? { recordVideo: { dir: path.join(process.env.TMPDIR, 'output'), size: viewport } } : {}),
  }
  const profile = weekly && process.env.WEEKLY_PROFILE
  if (profile) assert(path.resolve(profile).startsWith(path.resolve(process.env.TMPDIR) + '/'))
  const browser = profile ? null : await chromium.launch({ channel: 'chromium' })
  const ctx = profile
    ? await chromium.launchPersistentContext(profile, { ...options, channel: 'chromium' })
    : await browser.newContext(options)
  const p = ctx.pages()[0] || (await ctx.newPage()),
    errors = [],
    samples = []
  // Switch only the served files, retaining the same origin and browser sandbox.
  // The ghost, times and preferences come from actually playing the old game.
  let useOld = Boolean(before)
  const http = require('node:http')
  const local = http.createServer((req, res) => {
    // AudioWorklet requests bypass Playwright page routes. Keep them on
    // the same HTTP origin as the Godot bootstrap, wasm and content.
    const from = new URL(useOld ? before : base)
    const asset = new URL(req.url, from)
    if (asset.origin !== from.origin) {
      res.writeHead(403)
      res.end()
      return
    }
    const request = http.get(asset, (assetResponse) => {
      res.writeHead(assetResponse.statusCode, {
        'content-type': assetResponse.headers['content-type'] || 'application/octet-stream',
        'cache-control': 'no-store',
      })
      assetResponse.pipe(res)
    })
    request.on('error', (e) => {
      errors.push(e.message)
      res.destroy()
    })
    res.on('close', () => request.destroy())
  })
  if (before) await new Promise((resolve) => local.listen(0, '127.0.0.1', resolve))
  const served = before ? 'http://127.0.0.1:' + local.address().port + '/' : base
  p.on('response', (r) => {
    if (r.status() >= 400 && !r.url().endsWith('/favicon.ico'))
      errors.push([r.status(), new URL(r.url()).pathname])
  })
  p.on('pageerror', (e) => errors.push(e.message))
  p.on('console', (m) => {
    if (/SCRIPT ERROR|ERROR:|shader error|WebGL: CONTEXT_LOST/i.test(m.text()))
      errors.push(m.text().slice(0, 200))
  })
  if (weekly) await capture.arm(p)
  const c = await ctx.newCDPSession(p)
  const t = (type, ...touchPoints) => c.send('Input.dispatchTouchEvent', { type, touchPoints })
  const shot = (name) => p.screenshot({ path: path.join(dir, name + '.jpg'), quality: 96, scale: 'css' })
  const state = () => p.evaluate(() => window.__tougeRun)
  const racing = async () =>
    p.waitForFunction(
      () =>
        window.__tougeRun?.race?.phase === 'RUNNING' &&
        !window.__tougeRun.paused &&
        !document.querySelector('#launch'),
      null,
      { timeout: 60000 },
    )
  const open = async () => {
    const query =
      '?lang=zh&track=' + (guia ? 'TRK-15' : 'TRK-01') + '&time=day&weather=clear&car=gt' +
      (traffic ? '&traffic=1' : contest ? '&vs=2' : '')
    await p.goto(served + query, {
      waitUntil: 'domcontentloaded',
      timeout: 65000,
    })
    await racing()
  }
  const drive = async (label) => {
    const start = await state()
    if (guia) {
      assert.equal(start.track, 'TRK-15')
      assert(start.race.valid && !start.race.splits.length && !start.coach.practice)
      // Closed loop. Look ahead across the timing line without snapping back to sample 0.
      const { samples } = JSON.parse(fs.readFileSync('game/resources/guia.json', 'utf8'))
      road = samples.concat(samples.slice(0, 64)).map(([x, , z, , h, k]) => ({ x, z, h, k }))
    }
    let last = start
    if (contest)
      assert((traffic ? start.traffic.on : start.versus.on) && start.race.valid && !start.race.splits.length)
    if (weekly) {
      const key = start.track + (start.reverse ? '-REV' : '')
      assert(guides[key], 'no road samples for ' + key)
      road = guides[key].map(([x, z, h, k]) => ({ x, z, h, k }))
    }
    console.log(
      'start',
      start.track,
      start.race.valid,
      start.best_ms,
      start.controls.steer_level,
      start.controls.brake_level,
    )
    const origin = { x: 93, y: 307, id: 1 }
    await t('touchStart', origin)
    let recording = false
    let gas = false,
      brake = false,
      i = 0,
      prev = null,
      slow = 0,
      time = -1,
      peak = 0,
      steer0 = 0,
      reset = 0
    for (let step = 0; step < (guia ? 3200 : 800); step++) {
      await p.waitForFunction(
        ({ time, prev }) => {
          const { race, telemetry } = window.__tougeRun
          return (
            race.time_ms > time ||
            race.phase === 'FINISHED' ||
            (prev && (prev[0] !== telemetry.pos[0] || prev[1] !== telemetry.pos[2]))
          )
        },
        { time, prev },
        { timeout: 10000 },
      )
      const s = await state(),
        v = s.telemetry,
        px = v.pos[0],
        pz = v.pos[2],
        speed = v.speed_kmh / 3.6
      time = s.race.time_ms
      if (s.race.phase === 'FINISHED') {
        if (contest) events.push({ name: label + '-flag', time, race: s.race, traffic: s.traffic })
        break
      }
      if (weekly && !recording && s.run.progress >= 0.94) {
        await capture.start(p)
        recording = true
      }
      let best = Infinity,
        idx = i
      const findSpawn = step === 0 && start.coach?.practice
      for (let j = Math.max(0, i - 9); j < (findSpawn ? road.length : Math.min(i + 32, road.length)); j++) {
        const dist = Math.hypot(road[j].x - px, road[j].z - pz)
        if (dist < best) {
          best = dist
          idx = j
        }
      }
      i = idx
      const look = road[Math.min(i + Math.round((10 + speed * 0.68) / 2), road.length - 1)]
      const tangent = road[i].h
      let heading = tangent
      if (prev && Math.hypot(px - prev[0], pz - prev[1]) > 1) {
        heading =
          Math.atan2(prev[0] - px, prev[1] - pz) + (v.slip_angle_deg * Math.PI) / 180 + v.yaw_rate * 0.12
      }
      const angle = wrap(heading - Math.atan2(px - look.x, pz - look.z))
      let steer = clamp(angle * 1.65, -0.58, 0.58)
      if (Math.abs(steer) < 0.012) steer = 0
      const defending = weekly && start.series.round === 3
      const wet = weekly && start.series.round === 2
      let target = defending ? 41 : wet ? 25 : 29
      // Vary the approach on the second race using just throttle and brake.
      if (contest && label === 'defend') target = clamp(Number(courseFile || 27), 22, 34)
      for (let j = i; j < Math.min(i + 53, road.length); j++)
        target = Math.min(
          target,
          Math.sqrt(
            (defending ? 8.65 : wet ? 5.2 : 6.7) / Math.max(Math.abs(road[j].k), 0.0001) +
              2 * 6 * Math.max(0, (j - i) * 2 - 7),
          ),
        )
      const aimGas = speed < target - 0.08,
        aimBrake = speed > target + 1.6
      if (gas !== aimGas) {
        await p.keyboard[aimGas ? 'down' : 'up']('ArrowUp')
        gas = aimGas
      }
      if (brake !== aimBrake) {
        await p.keyboard[aimBrake ? 'down' : 'up']('ArrowDown')
        brake = aimBrake
      }
      if (steer !== steer0) {
        await t('touchMove', {
          ...origin,
          x: origin.x + Math.sign(steer) * 52.65 * (0.07 + 0.93 * Math.pow(Math.abs(steer), 1 / 1.35)),
        })
        steer0 = steer
      }
      slow = speed < 2 && time > 3500 ? slow + 1 : 0
      if (slow > 9 && reset < 3) {
        await p.keyboard.press('r')
        slow = 0
        reset++
        prev = null
      }
      if (slow > 16) throw Error('vehicle stuck')
      samples.push([
        time,
        i,
        s.run.progress,
        v.speed_kmh,
        v.wall_hits,
        +best.toFixed(2),
        v.drift_state,
        steer,
        v.slip_angle_deg,
        s.input.steer,
        gas,
        brake,
        s.versus?.gap_m,
        s.versus?.chase?.passes,
      ])
      if (
        invite &&
        label === 'receive' &&
        !s.coach.practice &&
        s.race.splits.length &&
        (samples.length < 2 || samples.at(-2)[14] !== s.race.splits.length)
      ) {
        await shot(label + '-sector-' + s.race.splits.length)
      }
      samples.at(-1)[14] = s.race.splits.length
      if (contest) {
        const changes = []
        const gate = s.race.splits.length
        if (gate > last.race.splits.length) changes.push('cp' + gate)
        for (const key of ['hits', 'overtakes']) {
          if (s.traffic[key] > last.traffic[key]) changes.push(key + s.traffic[key])
        }
        if (changes.length) {
          const name = [label, ...changes].join('-')
          await shot(name)
          events.push({
            name,
            time,
            race: s.race,
            traffic: s.traffic,
            build: s.build.built_utc,
            best: s.best_ms,
          })
          console.log(name, time, JSON.stringify(s.race.splits))
        }
        last = s
      }
      if (weekly && [31, 76, 141].includes(step)) await shot(label + '-' + step)
      if (step % 80 === 0) console.log(step, time, i, v.speed_kmh, v.wall_hits, best.toFixed(1), reset)
      peak = Math.max(peak, v.speed_kmh)
      prev = [px, pz]
    }
    await t('touchEnd')
    await p.keyboard.up('ArrowUp')
    await p.keyboard.up('ArrowDown')
    await p.waitForTimeout(1250)
    await shot(label + '-finish')
    if (recording) {
      const clip = path.join(dir, 'endings', label)
      fs.mkdirSync(path.dirname(clip), { recursive: true })
      await p.waitForTimeout(620)
      const { report } = await capture.save(p, clip, start.series.id, errors)
      const pre = report.samples.filter((x) => x.phase === 'RUNNING')
      const end = report.samples.at(-1)
      if ('vehicle_gain' in end.fx) {
        assert(pre.length > 0 && pre.every((x) => x.fx.vehicle_gain === 1))
        assert(end.fx.vehicle_gain <= 0.25 && end.fx.skid <= 0.03)
        assert(end.series.cue)
      }
      assert.equal(report.state, 'running')
      assert.equal(report.samples.at(-1).phase, 'FINISHED')
    }
    const finish = await state()
    console.log(
      'finish',
      finish.race.phase,
      finish.race.final_ms,
      finish.race.valid,
      finish.race.new_record,
      finish.best_ms,
      finish.telemetry.wall_hits,
      errors.length,
    )
    fs.writeFileSync(
      path.join(dir, (label === 'valid' ? '' : label + '-') + 'finish.json'),
      JSON.stringify({ peak, start, finish, errors }, null, 2),
    )
    assert.equal(finish.race.phase, 'FINISHED')
    if (contest) {
      assert.equal(events.at(-1).name, label + '-flag')
      assert.deepEqual(finish.traffic, events.at(-1).traffic, 'traffic totals changed after the flag')
      assert.equal(finish.race.time_ms + finish.race.penalty_ms, finish.race.final_ms)
    }
    return finish
  }
  try {
    if (weekly) {
      const board = async (name) => {
        await p.goto(base + '?lang=' + (process.env.SERIES_LANG || 'zh'), { waitUntil: 'domcontentloaded' })
        await p.locator('[data-launch=series]').tap({ timeout: 12000 })
        await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 45000 })
        await p.waitForTimeout(950)
        await shot(name)
      }
      await board('board')
      await p.touchscreen.tap(603, 331)
      for (let round = Number(process.env.FIRST_ROUND || 1); round <= 3; round++) {
        await racing()
        const start = await state()
        assert(start.series?.id?.startsWith('week-'))
        assert.equal(start.series.round, round)
        assert.equal(start.series.times.length, round - 1)
        await shot('round' + round + '-start')
        const result = await drive('round' + round)
        console.log(result.series, result.corner_exit)
        assert(result.series.result.passed)
        assert.equal(result.series.result.awarded, round === 3)
        assert.equal(result.series.cue, round === 3 ? 'stage_award' : 'stage_pass')
        if (round === 3) assert.deepEqual(result.series.result.stage_bests, result.series.times)
        else assert(result.series.ready)
        assert.equal(result.series.times.length, round)
        assert.equal(start.best_ms, 0)
        assert.equal(result.best_ms, result.series.times[round - 1])
        assert(!result.ghost.loaded)
        if (round === 1) {
          await p.waitForTimeout(1750)
          await board('resume')
          await p.touchscreen.tap(600, 332)
        } else if (round === 2) {
          await p.touchscreen.tap(422, 279)
        }
      }
      await p.waitForTimeout(1450)
      await board('complete')
      await open()
      const free = await state()
      assert.equal(free.best_ms, 0)
      assert.equal(free.ghost.pace, true)
      assert.equal(free.coach.best_link, 0)
      fs.writeFileSync(path.join(dir, 'free-after-series.json'), JSON.stringify(free, null, 2))
      assert.deepEqual(errors, [])
      return
    }
    if (invite) {
      const receiving = choice === 'receive'
      const original = receiving ? JSON.parse(fs.readFileSync(courseFile, 'utf8')) : null
      const startURL = receiving
        ? new URL(original.detailed, base)
        : new URL('?lang=zh&track=TRK-01&car=gt&time=day&ignored=extra#unused', base)
      assert.equal(startURL.origin, new URL(base).origin)
      if (receiving) {
        // Set an actual preference in the recipient's fresh context. No save injection.
        await p.goto(base + '?lang=en', { waitUntil: 'domcontentloaded' })
        await p.locator('[data-launch=settings]').tap({ timeout: 15000 })
        await p.waitForFunction(() => !document.querySelector('#launch'), null, { timeout: 45000 })
        await p.waitForTimeout(775)
        await p.touchscreen.tap(177, 94)
        await p.waitForTimeout(1300)
        await shot('local-controls')
      }
      await p.goto(startURL.href, { waitUntil: 'domcontentloaded' })
      await racing()
      const initial = await state()
      assert.equal(initial.best_ms, 0)
      assert(initial.ghost.pace)
      assert.equal(initial.track, 'TRK-01')
      assert.equal(initial.car, 'gt')
      assert(initial.race.valid)
      if (receiving) {
        assert.equal(initial.race.challenge.target, original.ms)
        assert.equal(initial.controls.steer_level, 5)
        assert.equal(initial.controls.brake_level, 5)
        assert.equal(initial.race.challenge.sectors.length, 3)
        assert.equal(initial.coach.best_link, 0)
      } else assert(!initial.race.challenge)
      await shot('start')
      const result = await drive(choice)
      assert(result.race.valid && result.race.new_record)
      assert.equal(result.best_ms, result.race.final_ms)
      if (receiving) {
        assert.equal(result.race.challenge.gap, result.race.final_ms - original.ms)
        assert.deepEqual(
          result.race.sectors.delta,
          result.race.sectors.times.map((x, i) => x - original.sectors[i]),
        )
      }
      // Only open the local modal. No clipboard access or OS share invocation.
      await p.touchscreen.tap(583, 343)
      const dialog = p.locator('#touge-share-dialog')
      await dialog.waitFor({ state: 'visible', timeout: 4000 })
      const input = dialog.locator('input[readonly]')
      const plain = new URL(await input.inputValue())
      const box = dialog.locator('input[type=checkbox]')
      assert.equal(await box.isChecked(), false)
      assert.equal(plain.origin, new URL(base).origin)
      assert.equal(plain.hash, '')
      assert.deepEqual(Array.from(plain.searchParams.keys()).sort(), ['beat', 'car', 'time', 'track'])
      assert.equal(+plain.searchParams.get('beat'), result.race.final_ms)
      assert.equal(plain.searchParams.get('track'), result.track)
      assert.equal(plain.searchParams.get('car'), result.car)
      assert.equal(plain.searchParams.get('time'), 'day')
      await shot('plain')
      await box.check()
      const detailed = new URL(await input.inputValue())
      assert.equal(detailed.searchParams.get('gates'), [...result.race.splits, result.race.time_ms].join('.'))
      await shot('with-times')
      await box.uncheck()
      assert.equal(await input.inputValue(), plain.href)
      await dialog.locator('button').last().tap()
      await dialog.waitFor({ state: 'hidden' })
      fs.writeFileSync(
        path.join(dir, 'invitation.json'),
        JSON.stringify(
          {
            plain: plain.search,
            detailed: detailed.search,
            ms: result.race.final_ms,
            sectors: result.race.sectors.times,
          },
          null,
          2,
        ),
      )
      if (receiving) {
        await p.touchscreen.tap(505, 341)
        await racing()
        const atBend = await state()
        assert(atBend.coach.practice && !atBend.race.challenge)
        await drive('practice')
        await p.touchscreen.tap(422, 281)
        await racing()
        const full = await state()
        assert.equal(full.race.challenge.target, original.ms)
        assert.equal(full.best_ms, result.race.final_ms)
        assert.equal(full.controls.brake_level, 5)
        await shot('replay')
        fs.writeFileSync(path.join(dir, 'practice-replay.json'), JSON.stringify({ atBend, full }, null, 2))
      }
      assert.deepEqual(errors, [])
      console.log(
        'local invitation',
        choice,
        result.race.final_ms,
        result.race.challenge || '',
        detailed.search,
      )
      return
    }
    await open()
    // On the first duel, give the rival a real head start. Beating this
    // time on retry must still compare against the first finish.
    if (choice === 'duel') await p.waitForTimeout(7400)
    const finish = await drive(before ? 'original' : 'valid')
    assert(finish.race.valid)
    assert(finish.race.new_record)
    assert.equal(finish.best_ms, finish.race.final_ms)
    assert.equal(finish.race.splits.length, 2)
    await p.waitForTimeout(1850)
    useOld = false
    await open()
    await p.waitForTimeout(700)
    await shot('reload')
    const reload = await state()
    fs.writeFileSync(path.join(dir, 'reload.json'), JSON.stringify(reload, null, 2))
    console.log('reload', reload.best_ms, reload.ghost)
    if (contest) {
      assert.equal(reload.best_ms, finish.race.final_ms)
      assert.equal(reload.build.built_utc, finish.build.built_utc)
      const gridWait = clamp(Number(process.env.RETRY_GRID_MS || 0), 0, 8500)
      if (gridWait) await p.waitForTimeout(gridWait)
      const second = await drive('defend')
      assert(second.race.valid && (traffic ? second.traffic.on : second.versus.on))
      const segments = ({ splits: [a, b], time_ms: end }) => [a, b - a, end - b]
      const times = segments(second.race)
      const previous = segments(finish.race)
      const delta = times.map((time, index) => time - previous[index])
      assert.deepEqual(second.race.sectors.times, times)
      assert.deepEqual(second.race.sectors.delta, delta)
      assert.equal(second.race.sectors.practice, 0)
      assert.equal(
        delta.reduce((a, b) => a + b),
        second.race.time_ms - finish.race.time_ms,
      )
      fs.writeFileSync(
        path.join(dir, 'comparison.json'),
        JSON.stringify(
          { gridWait, previous, times, delta, traffic: second.traffic, versus: second.versus },
          null,
          2,
        ),
      )
      console.log(choice + ' sectors', times, delta, traffic ? second.traffic : second.versus.gap_m)
      assert.equal(second.race.splits.length, 2)
      assert.equal(second.best_ms, Math.min(finish.race.final_ms, second.race.final_ms))
      if (traffic) assert(second.traffic.hits > 0 && second.traffic.overtakes > 0)
      else assert(second.race.new_record && second.best_ms < finish.best_ms)
      assert.deepEqual(errors, [])
      return
    }
    assert.equal(reload.best_ms, finish.best_ms)
    assert.equal(reload.ghost.pace, false)
    if (guia) {
      assert.equal(reload.track, finish.track)
      assert.equal(reload.car, finish.car)
      assert.deepEqual(reload.controls, finish.controls)
      assert(reload.ghost.samples > 0)
      assert.equal(reload.ghost.samples, finish.ghost.samples)
      if (before) {
        assert.notEqual(reload.build.built_utc, finish.build.built_utc)
        const next = await drive('updated')
        assert(next.race.valid && next.race.splits.length === 2)
        assert.equal(next.best_ms, Math.min(finish.best_ms, next.race.final_ms))
        await p.waitForTimeout(1850)
        await open()
        const restored = await state()
        assert.equal(restored.best_ms, next.best_ms)
        assert.equal(restored.ghost.samples, next.ghost.samples)
        assert.deepEqual(restored.controls, reload.controls)
        fs.writeFileSync(path.join(dir, 'restored.json'), JSON.stringify(restored, null, 2))
      }
    } else if (before) {
      assert.notDeepEqual(finish.build, reload.build)
      assert.equal(finish.ghost.samples, reload.ghost.samples)
      assert.equal(reload.coach.best_link, 0)
      const next = await drive('updated')
      assert(next.race.valid && next.race.splits.length === 2)
      assert.equal(next.best_ms, Math.min(next.race.final_ms, finish.best_ms))
      assert(next.race.links.run > 0 && next.race.links.new && next.coach.best_link === next.race.links.run)
      assert(next.race.sectors.bend.id > 0 && next.race.sectors.delta.length === 3)
      await p.touchscreen.tap(505, 341)
      await racing()
      await shot('practice')
      const practice = await drive('practice')
      assert(practice.coach.practice && !practice.race.valid)
      assert(practice.coach.corner.includes(String(next.race.sectors.bend.id)))
      assert.equal(practice.coach.best_link, next.coach.best_link)
      await p.touchscreen.tap(422, 281)
      await racing()
      await shot('full')
      const full = await state()
      assert(full.race.valid && !full.coach.practice)
      await open()
      await p.waitForTimeout(500)
      await shot('restored')
      const restored = await state()
      for (const x of [full, restored]) {
        assert.equal(x.best_ms, next.best_ms)
        assert.equal(x.coach.best_link, next.coach.best_link)
        assert.equal(x.ghost.samples, next.ghost.samples)
        assert.equal(x.ghost.pace, false)
        assert.equal(x.track, next.track)
        assert.equal(x.car, next.car)
        assert.equal(x.reverse, next.reverse)
        assert.deepEqual(x.controls, reload.controls)
      }
      fs.writeFileSync(path.join(dir, 'restored.json'), JSON.stringify({ full, restored }, null, 2))
      console.log(
        'upgraded and practised',
        next.race.links,
        next.race.sectors.bend,
        practice.coach.corner,
        restored.ghost,
      )
    }
    assert.deepEqual(errors, [])
  } catch (e) {
    await shot('problem').catch(() => {})
    throw e
  } finally {
    fs.writeFileSync(path.join(dir, 'samples.json'), JSON.stringify(samples))
    if (contest) fs.writeFileSync(path.join(dir, 'events.json'), JSON.stringify(events, null, 2))
    if (record) {
      await p.close()
      await p
        .video()
        .saveAs(
          path.join(dir, weekly ? 'weekly.webm' : invite || contest ? choice + '.webm' : 'upgrade.webm'),
        )
      await p.video().delete()
    }
    await ctx.close()
    if (browser) await browser.close()
    if (before) local.close()
  }
})().catch((e) => {
  console.error(e.stack?.slice(0, 600) || e.message)
  process.exitCode = 1
})
