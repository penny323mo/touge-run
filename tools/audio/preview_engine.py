"""Renders a listening preview of the in-game engine mix (same layers, reference rpm and crossfade as
CarFx.engine_mix): idle, a pull through the revs with gear changes, a lift-off, then a slide.
  ../_toolchain/pyenv/bin/python -I tools/audio/preview_engine.py <loops_dir> <synth_engine.wav> <pop.wav> <skid.wav> <out.wav>
"""
import sys, wave
import numpy as np
RATE = 22050


def read(p):
    with wave.open(p) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype='<i2').astype(np.float64) / 32768.0
        return x, w.getframerate()


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def player(loop, rate_ratio):
    """Resample a looping buffer with a time-varying playback rate (like pitch_scale)."""
    pos = np.cumsum(rate_ratio) % len(loop)
    i0 = pos.astype(int)
    f = pos - i0
    return loop[i0] * (1 - f) + loop[(i0 + 1) % len(loop)] * f


def main(loops, synth_p, pop_p, skid_p, out):
    low, _ = read(loops + '/engine_low.wav')
    mid, _ = read(loops + '/engine_mid.wav')
    syn, _ = read(synth_p)
    pop, _ = read(pop_p)
    skid, _ = read(loops + '/skid_rec.wav')
    T = 14.0
    n = int(T * RATE)
    t = np.arange(n) / RATE
    rpm = np.full(n, 900.0)
    thr = np.zeros(n)
    # 0-1.5 idle; 1.5-9 pull through gears 1-4; 9-10 lift-off; 10-14 slide at ~5500 rpm
    gears = [(1.5, 3.2, 1800, 7000), (3.2, 5.2, 4300, 7100), (5.2, 7.3, 4700, 7200), (7.3, 9.0, 5100, 7300)]
    for a, b, r0, r1 in gears:
        m = (t >= a) & (t < b)
        rpm[m] = r0 + (r1 - r0) * ((t[m] - a) / (b - a)) ** 0.8
        thr[m] = 1.0
    m = (t >= 9.0) & (t < 10.0); rpm[m] = 7300 - 2300 * (t[m] - 9.0); thr[m] = 0.0
    m = t >= 10.0; rpm[m] = 5400 + 300 * np.sin(t[m] * 3); thr[m] = 0.8
    k = 1 - np.exp(-10.0 / RATE)
    for i in range(1, n):   # the game's rpm smoothing
        rpm[i] = rpm[i - 1] + (rpm[i] - rpm[i - 1]) * min(1.0, k * 40)
    load = thr
    to_mid = smooth(1500, 2400, rpm); top = smooth(4500, 7500, rpm)
    level = 0.32 + (0.62 - 0.32) * load
    g_low = (1 - to_mid) * level; g_mid = to_mid * level * (1 - 0.35 * top); g_syn = top * level * 0.55
    y = player(low, np.clip(rpm / 1302.0, 0.5, 2.4)) * g_low
    y += player(mid, np.clip(rpm / 2616.0, 0.45, 3.2)) * g_mid
    y += player(syn, np.clip(rpm / 2400.0, 0.4, 3.6)) * g_syn
    for s in (9.05, 9.16, 9.3):     # overrun pops
        i = int(s * RATE); y[i:i + len(pop)] += pop[: n - i] * 0.35
    sk = player(skid, np.full(n, 0.95)) * 0.4 * smooth(10.0, 10.3, t)
    y += sk
    y = y / max(1e-6, np.max(np.abs(y))) * 0.9
    with wave.open(out, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes((y * 32767).astype('<i2').tobytes())
    print('preview', out, f'{T:.0f} s')


if __name__ == '__main__':
    main(*sys.argv[1:6])
