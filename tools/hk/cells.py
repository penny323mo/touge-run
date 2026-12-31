"""Offline spatial batching. Each cell becomes one indexed Godot draw per visible layer."""
from pathlib import Path
import argparse
import struct

import numpy as np

# Small cells save work on the mountainside. Tall towers use a more distant
# threshold instead of increasing the drawing distance of every shopfront.
CELL_METRES = {'terrain': 230, 'hills': 910, 'skyline': 760, 'district': 166, 'landmarks': 180,
               'structures': 144, 'viaduct': 165, 'paving': 138, 'tunnel': 210, 'street': 134}


def surface(src, dest, size):
    with np.load(src, allow_pickle=False) as data:
        p, n, uv, c, faces = [data[k] for k in ('p','n','uv','c','i')]
    assert p.shape == n.shape == (len(c),3)
    assert uv.shape == (len(p),2) and c.shape == (len(p),4)
    assert faces.shape[1] == 3 and 0 <= faces.min() <= faces.max() < len(p)
    assert np.all(np.abs(np.linalg.norm(n, axis=1) - 1.) < .02)
    assert np.min(c) >= 0 and np.max(c[:,:3]) <= 1
    assert np.max(c[:,3]) <= 255 and np.all(c[:,3] == c[:,3].round())
    # Material is constant on each triangle, including rock/grass transitions.
    assert np.all(np.ptp(c[faces,3], axis=1) == 0)
    assert all(np.isfinite(v).all() for v in [p,n,uv,c])
    center = p[faces].mean(1)
    keys = np.floor(center[:,[0,2]] / size).astype(int)
    cell = keys[:,0]*65536 + keys[:,1]
    order = np.argsort(cell, kind='stable')
    groups = np.split(order,np.flatnonzero(np.diff(cell[order]))+1)
    # Store material in the colour alpha byte. No texture format conversion
    # is applied to the sRGB vertex tint in the compatibility renderer.
    rgba = c.astype('<f4')
    rgba[:,3] /= 255
    with dest.open('wb') as f:
        f.write(struct.pack('<4sI', b'HKM1', len(groups)))
        for selection in groups:
            idx, remap = np.unique(faces[selection].ravel(), return_inverse=True)
            f.write(struct.pack('<II',len(idx),remap.size))
            for a in (p,n,uv,rgba):
                f.write(a[idx].astype('<f4').tobytes())
            f.write(remap.astype('<i4').tobytes())
    print(src.name,'cells',len(groups),'vertices',len(p),'triangles',len(faces))


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('src',type=Path)
    cli.add_argument('out',type=Path)
    cli.add_argument('layers',nargs='+',choices=list(CELL_METRES))
    args = cli.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    for layer in args.layers:
        surface(args.src/(layer+'.npz'),args.out/(layer+'.hkm'),CELL_METRES[layer])
