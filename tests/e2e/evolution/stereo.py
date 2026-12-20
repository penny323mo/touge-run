"""Compare sides of captured game audio. Keep all channels, no levelling."""
import array
import json
import math
import pathlib
import subprocess
import sys


def db(energy):
    return round(10 * math.log10(max(1e-12, energy)), 3)


for folder in map(pathlib.Path, sys.argv[1:]):
    table = {}
    for file in sorted(folder.glob('*.webm')):
        pcm = subprocess.check_output(['ffmpeg', '-loglevel', 'error', '-i', str(file),
                                       '-vn', '-ac', '2', '-ar', '48000', '-f', 'f32le', '-'])
        samples = array.array('f', pcm)
        if sys.byteorder == 'big':
            samples.byteswap()
        rows = []
        for i in range(0, len(samples) - 24000, 24000):
            left, right = samples[i:i+24000:2], samples[i+1:i+24000:2]
            l = db(sum(x * x for x in left) / len(left))
            r = db(sum(x * x for x in right) / len(right))
            side = db(sum((a - b)**2 for a,b in zip(left, right)) / len(left))
            rows.append(dict(sec=i/96000, left=l, right=r, balance=round(r-l, 3), side=side))
        assert rows
        window = [row['balance'] for row in rows if 2 <= row['sec'] < 6]
        mean = round(sum(window) / len(window), 3)
        print(file.stem, 'right minus left 2-6s', mean, 'max channel difference', max(x['side'] for x in rows))
        table[file.stem] = dict(mean_R_minus_L_2_to_6=mean, chunks=rows)
    (folder/'stereo.json').write_text(json.dumps(table, indent=2))
