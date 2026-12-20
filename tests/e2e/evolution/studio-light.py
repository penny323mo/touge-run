#!/usr/bin/env python3
"""Inspect untouched RGB frames from orbit.cjs. Never rewrite a capture."""
import json
import subprocess
import sys
from pathlib import Path


def sample(src):
    # Local coordinates in the 1088 x 468 open-detail.png desktop crop.
    # Door above the number, and the hood with the raised wing.
    data = subprocess.check_output(['ffmpeg', '-loglevel', 'error', '-i', str(src),
                                    '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-'])
    width = 1088
    if len(data) != width * 468 * 3:
        raise ValueError('Expected 1280 x 720 orbit desktop at device scale 1')
    report = {}
    for region, box in [('door', (380, 236, 540, 264)), ('bonnet', (751, 237, 907, 279)),
                        ('shoulder', (215, 206, 289, 231))]:
        x0, y0, x1, y1 = box
        light = []
        white = 0
        for y in range(y0, y1):
            for x in range(x0, x1):
                i = 3 * (y * width + x)
                r, g, b = data[i:i + 3]
                white += min(r, g, b) >= 250
                light.append(round(.2126 * r + .7152 * g + .0722 * b))
        light.sort()
        report[region] = dict(area=box, n=len(light), near_white_pixels=white,
                              white_pct=round(100 * white / len(light), 2),
                              luma_p10_50_90=[light[int(q * len(light))] for q in (.1, .5, .9)])
    return report


for directory in sys.argv[1:]:
    folder = Path(directory)
    runs = json.loads((folder / 'run.json').read_text(encoding='utf-8'))
    if runs['viewport'] != {'width': 1280, 'height': 720} or runs['errors']:
        raise ValueError('Desktop render with no errors required')
    print(json.dumps(dict(build=runs['build'], roi=sample(folder / 'open-detail.png'))))
