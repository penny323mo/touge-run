"""Compare two actual Web Audio captures. See engines.cjs for the drive.
Uses NumPy in the project's existing audio environment and FFmpeg for decoding.
An optional listening copy alternates old/new. No volume matching or synthesis.
"""
import argparse
import json
import math
from pathlib import Path
import subprocess

import numpy as np


RATE = 48000
CARS = ['muscle', 'hyper', 'liner', 'coupe', 'sedan', 'pod']
CONTROL = ['gt', 'tofu']


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def require(ok, explanation):
    if not ok:
        raise ValueError(explanation)


def db(samples):
    return float(20 * math.log10(max(1e-7, np.mean(samples ** 2) ** 0.5)))


def get(path, car, modified):
    drive = read(path / (car + '-drive.json'))
    take = read(path / (car + '.json'))
    expected = car if modified and car in CARS else 'original'
    require(take['state'] == 'running' and not take['errors'] and not drive['errors'], car + ' capture')
    require(take['query'] == drive['query'], car + ' capture query')
    require(all(s['fx'].get('engine_note', 'original') == expected for s in take['samples']), car + ' voice')
    require(all(m['car'] == car for m in drive['marks']), car + ' selection')
    require([n for n in drive['packs'] if n.startswith('car_')] == (
        [] if car == 'gt' else ['car_' + car + '.pck']), car + ' unexpected downloads')
    if modified:
        require(any(s['fx']['rpm'] == 6800 and s['speed'] == 0 for s in take['samples']), car + ' held revs')
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-xerror', '-i', str(path / (car + '.webm')),
                                   '-vn', '-ac', '2', '-ar', str(RATE), '-f', 'f32le', '-'])
    y = np.frombuffer(raw, dtype='<f4').reshape(-1, 2)
    require(np.isfinite(y).all(), car + ' non-finite output')
    marks = {s['label']: s['t'] for s in drive['marks']}
    green = marks['green'] / 1000
    at = lambda t: int(round(t * RATE))
    require(2.4 < green < 3.7 and len(y) > at(green + 4.9), car + ' missing start')
    # Observe the centre of the pre-start motor hold, between countdown cues.
    steady = y[at(1.27):at(1.77)].mean(axis=1)
    power = np.abs(np.fft.rfft(np.hanning(len(steady)) * steady)) ** 2
    hz = np.fft.rfftfreq(len(steady), 1 / RATE)
    power[hz < 45] = 0
    peak_at = float(hz[power.argmax()])
    # Use the same relative window on both actual drives. Exclude the
    # departure cue, brake, audio activation and initial suspension settling.
    throttle = y[at(green + .55):at(green + 3.35)]
    level = db(throttle)
    quiet = min(db(v) for v in np.split(throttle, 28))
    peak = float(np.max(np.abs(y)))
    require(quiet > -51 and peak < 1, car + ' clipping or unexpectedly silent')
    return drive, y[at(green - .58):at(green + 3.82)], {
        'peak': round(peak, 4), 'drive_dbfs': round(level, 2), 'min_window_dbfs': round(quiet, 2),
        'strongest_hz': round(peak_at), 'engine_note': expected,
        'energy_around_peak_pct': round(100 * power[np.abs(hz - peak_at) <= 6].sum() / power.sum(), 2),
    }


def compare(a, b, out, label):
    rows, audio = {}, []
    for car in CARS + CONTROL:
        old, u, before = get(a, car, False)
        new, v, after = get(b, car, True)
        require((old['browser'], old['query']) == (new['browser'], new['query']), car + ' unmatched drive')
        require(abs(after['drive_dbfs'] - before['drive_dbfs']) <= 3, car + ' changed level by over 3 dB')
        rows[car] = {'before': before, 'after': after}
        print(car, before['strongest_hz'], after['strongest_hz'], before['drive_dbfs'], after['drive_dbfs'],
              after['energy_around_peak_pct'], after['peak'])
        if car in CARS:
            audio.extend([u, v])
    require(len({read(a / (c + '-drive.json'))['build'] for c in rows}) == 1, 'mixed source versions')
    require(len({read(b / (c + '-drive.json'))['build'] for c in rows}) == 1, 'mixed target versions')
    out.mkdir(exist_ok=True, parents=True)
    report = {'base': old['build'], 'candidate': new['build'], 'browser': new['browser'], 'cars': rows,
              'order': CARS, 'audio': '4.4 s before then after, each pair. No gain change.'}
    (out / (label + '.json')).write_text(json.dumps(report, indent=2) + '\n')
    subprocess.run(['ffmpeg', '-v', 'error', '-nostdin', '-f', 'f32le', '-ac', '2', '-ar', str(RATE),
                    '-i', '-', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', str(out / (label + '.m4a'))],
                   input=np.concatenate(audio).astype('<f4').tobytes(), check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('before', type=Path)
    parser.add_argument('after', type=Path)
    parser.add_argument('out', type=Path)
    parser.add_argument('--label', default='engine-comparison')
    args = parser.parse_args()
    compare(args.before, args.after, args.out, args.label)
