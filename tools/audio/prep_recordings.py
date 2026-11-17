"""Turns the downloaded engine / tyre recordings into seamless mono loops for the game.

Run with the toolchain python (numpy + ffmpeg):
  ../_toolchain/pyenv/bin/python -I tools/audio/prep_recordings.py <src_dir> <out_dir>
Sources (see licenses/LICENSE_LEDGER.md):
  loop_0.wav                         domasx2, "racing car engine sound loops", OpenGameArt, CC0
  engine-loop/engine-loop-1.wav      qubodup, "Car Engine Loop 96kHz, 4s", OpenGameArt, CC-BY 3.0
  tires_squal_loop.wav               audible-edge (Tom Haigh), "Car tire squeal skid loop", OpenGameArt, CC-BY 3.0
Output: 22050 Hz mono 16-bit WAV loops, crossfaded at the seam, peak-normalised, with the frequency of
the strongest engine order printed (the game pitches each loop from that reference).
"""
import subprocess, sys, wave
import numpy as np

RATE = 22050


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def seamless(x, fade_s):
    """Crossfade the tail into the head: the result loops without a click."""
    f = int(fade_s * RATE)
    head, body, tail = x[:f], x[f:len(x) - f], x[len(x) - f:]
    ramp = np.linspace(0.0, 1.0, f)
    joined = tail * (1.0 - ramp) + head * ramp          # equal-gain is fine for correlated material
    return np.concatenate([body, joined])


def highpass(x, hz):
    a = np.exp(-2.0 * np.pi * hz / RATE)
    y = np.zeros_like(x)
    prev_x = prev_y = 0.0
    for i, v in enumerate(x):
        prev_y = a * (prev_y + v - prev_x)
        prev_x = v
        y[i] = prev_y
    return y


def dominant(x, lo, hi):
    sp = np.abs(np.fft.rfft(x * np.hanning(len(x))))
    fr = np.fft.rfftfreq(len(x), 1.0 / RATE)
    band = (fr > lo) & (fr < hi)
    return fr[band][np.argmax(sp[band])]


def save(path, x):
    x = x - x.mean()
    x = x / max(1e-6, np.max(np.abs(x))) * 0.89
    pcm = (x * 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def main(src, out):
    jobs = [
        ('engine_low', src + '/loop_0.wav', 0.08, (30, 70)),
        ('engine_mid', src + '/engine-loop/engine-loop-1.wav', 0.25, (60, 120)),
        ('skid_rec', src + '/tires_squal_loop.wav', 0.35, None),
    ]
    for name, path, fade, band in jobs:
        x = highpass(load(path), 25.0)
        y = seamless(x, fade)
        save(f'{out}/{name}.wav', y)
        ref = dominant(y, *band) if band else 0.0
        print(f'{name}: {len(y) / RATE:.2f} s, firing order {ref:.1f} Hz, seam step {abs(y[-1] - y[0]):.4f}')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
