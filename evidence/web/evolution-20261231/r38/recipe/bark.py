"""Isolate visible wood in two diagnostic renders. Sample normal game pixels only.

Input folders contain the real frames under their original names. The label
images are rendered separately, with unaltered instance transforms and depth.
Positions nearer the horizon include thin branches. The lower band avoids
the canopy as much as possible. Keep full diagnostic data separate from art.
"""
from pathlib import Path
import hashlib
import json
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_erosion

windows = {
    'fwd-481': (1060, 144, 1584, 410, 248),
    'fwd-729': (1000, 145, 1584, 410, 244),
    'rev-685': (0, 114, 565, 397, 218),
    'fwd-481/hotel': (0, 121, 570, 382, 234),
}


def image(path):
    data = np.asarray(Image.open(path).convert('RGB'))
    assert data.shape == (732, 1584, 3)
    return data.astype(np.int16), hashlib.sha256(path.read_bytes()).hexdigest()


def match(x, y):
    for key in ('camera', 'fov', 'car', 'road_m', 'size', 'msaa', 'scale',
                'track', 'reverse', 'time', 'weather'):
        assert x[key] == y[key], (key, x[key], y[key])
    assert x['msaa'] == 2 and x['scale'] == 1 and x['time'] == 'night' and x['weather'] == 'rain'


def identify(folder, name):
    a, first = image(folder / (name+'-id0.png'))
    b, second = image(folder / (name+'-id1.png'))
    diff = a-b
    # All three channels must switch. A magenta sign in place, a headlight
    # or a bright raindrop will not meet all three inequalities.
    # Normal colour grading turns flat green into yellow-green. The
    # observed red-channel separation in fully covered bark is 96/255.
    valid = (diff[..., 0] > 80) & (diff[..., 1] < -120) & (diff[..., 2] > 120)
    mask = binary_erosion(valid, structure=np.ones((3, 3), dtype=bool))
    record = json.loads((folder / (name+'.json')).read_bytes())
    return mask, record, (first, second)


def compare(index, sources):
    report = {}
    for view, (left, top, right, bottom, cut) in windows.items():
        name = 'TRK-16-night-rain-'+view.split('/')[0]
        mask, index_meta, ids = identify(index, name)
        entry = report[view] = dict(box=[left, top, right, bottom], split_y=cut,
                                    diagnostic_sha256=ids, samples={})
        interval = mask[top:bottom, left:right]
        pos = np.argwhere(interval) + (top, left)
        entry['index_sha256'] = hashlib.sha256(pos.astype('<i4').tobytes()).hexdigest()
        assert len(pos) >= 100, (view, len(pos))
        frames = []
        for label, folder in sources:
            meta = json.loads((folder / (name+'.json')).read_bytes())
            match(meta, index_meta)
            frame, digest = image(folder / (name+'.png'))
            assert digest == meta['hash']
            px = frame[pos[:, 0], pos[:, 1]]
            frames.append((label, digest, px @ np.array([.2126, .7152, .0722])))
        for title, segment in [('all', np.ones(len(pos), dtype=bool)), ('lower', pos[:, 0] >= cut)]:
            amount = int(segment.sum())
            assert amount > 30, (view, title, amount)
            result = entry['samples'][title] = dict(pixels=amount, frames={})
            for label, digest, values in frames:
                luma = values[segment]
                q = [round(float(v), 2) for v in np.quantile(luma, [.1, .5, .9])]
                print(view, title, amount, label, q, int((luma < 6).sum()))
                result['frames'][label] = dict(sha256=digest, p10_median_p90=q,
                                                under6=int((luma < 6).sum()))
    return report


if __name__ == '__main__':
    mask_dir, dest, *named = sys.argv[1:]
    dirs = [(tag, Path(path)) for tag, path in (arg.split('=', 1) for arg in named)]
    assert len(dirs) >= 2 and len(set(tag for tag, _ in dirs)) == len(dirs)
    evidence = compare(Path(mask_dir), dirs)
    with Path(dest).open('x') as output:
        output.write(json.dumps(evidence, indent=2)+'\n')
