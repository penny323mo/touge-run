"""Project the built double-decker into registered chase frames.

A changed pixel may also be a pedestrian within the projection. Use this
as an index to the PNGs and driving film, not proof against occlusion.
"""
from pathlib import Path
import argparse
import json
import math
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path('tools/hk/harbour/walk').resolve()))
from readmesh import triangles


def projection(matrix, vertices, size, angle):
    axes = np.array([list(map(float, txt.split(','))) for txt in re.findall(r'\(([^)]+)\)', matrix)])
    assert axes.shape == (4, 3)
    basis = axes[:3]
    assert np.max(np.abs(basis @ basis.T - np.eye(3))) < .0001
    local = (vertices - axes[3]) @ basis.T
    z = -local[:, :, 2:3]
    assert z.min() > .1
    f = .5*size[1]/math.tan(math.radians(.5*angle))
    pixel = .5*np.array(size) + local[:, :, :2]*np.array([f,-f])/z
    bitmap = Image.new('1', size)
    draw = ImageDraw.Draw(bitmap)
    for row in np.rint(pixel).astype('int32'):
        draw.polygon(row.ravel().tolist(), fill=1)
    return bitmap


def report(root):
    vertices = np.array([cell[1:] for cell in triangles('sightseeing')])
    assert vertices.shape[1:] == (3,3)
    result = {}
    for light in ('day-clear','night-rain'):
        for direction, stations in [('fwd',[462,481]),('rev',[529,542])]:
            for s in stations:
                key = f'TRK-16-{light}-{direction}-{s}'
                a,b = (root/name/key for name in ('before','after'))
                m,n = [json.loads(f.with_suffix('.json').read_bytes()) for f in (a,b)]
                assert m['camera'] == n['camera'] and m['car'] == n['car'] and m['fov'] == n['fov']
                one,two = (Image.open(item.with_suffix('.png')).convert('RGB') for item in (a,b))
                assert one.size == two.size == (1584,732)
                mask = projection(n['camera'],vertices,one.size,n['fov'])
                envelope = mask.getbbox()
                assert envelope, key
                l,t,r,d = envelope
                delta = np.abs(np.array(one,dtype=np.int16)-np.asarray(two)).max(axis=2)
                in_view = delta[np.asarray(mask)]
                changed = float((in_view>12).mean())
                row = dict(projected_bounds=list(envelope), canvas=list(two.size), projected_pixels=in_view.size,
                           differing_over_12_rgb=round(changed,4),
                           width_at_844=round((r-l)*844/1584,1),height_at_390=round((d-t)*390/732,1))
                result[key] = row
                print(key, row['projected_bounds'],row['width_at_844'],row['height_at_390'],row['differing_over_12_rgb'])
    return result


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('root',type=Path)
    cli.add_argument('--save',action='store_true')
    args = cli.parse_args()
    readings = report(args.root)
    path = args.root/'transit-views.json'
    if args.save:
        with path.open('x') as out:
            json.dump(readings,out,indent=2)
            out.write('\n')
    if path.exists():
        assert readings == json.loads(path.read_bytes())
