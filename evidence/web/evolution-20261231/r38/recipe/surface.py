"""Compare the stored Godot triangles to the road builder, then test coverage."""
import hashlib
import json
from pathlib import Path
import struct
import sys

import numpy as np
import kerb_audit
import mesh_audit


def packet(path):
    with path.open('rb') as f:
        assert f.read(4) == b'SR01'
        count, = struct.unpack('<I', f.read(4))
        assert 0 < count < 5000
        faces, materials = [], []
        for _ in range(count):
            nv, ni = struct.unpack('<II', f.read(8))
            assert 0 < nv < 1e6 and 0 < ni < 3e6 and ni % 3 == 0
            xyz = np.frombuffer(f.read(nv * 12), '<f4').reshape(nv, 3)
            ids = np.frombuffer(f.read(ni * 4), '<i4').reshape(-1, 3)
            codes = np.frombuffer(f.read(nv), 'u1')
            assert len(codes) == nv and ids.min() >= 0 and ids.max() < nv
            assert np.isfinite(xyz).all()
            assert np.all(codes[ids] == codes[ids[:, :1]])
            faces.append(xyz[ids])
            materials.append(codes[ids[:, 0]])
        assert f.read(1) == b''
    return np.concatenate(faces), np.concatenate(materials), count


def identity(xyz, tags):
    # Ignore batching order but preserve the face count, winding, coordinates and material.
    rows = np.concatenate([tags.reshape(-1, 1), xyz.reshape(len(xyz), 9)], axis=1)
    packed = np.ascontiguousarray(rows, dtype='<f4').view('V40').ravel()
    return hashlib.sha256(np.sort(packed).tobytes()).hexdigest()


def inspect(src, dump):
    planned, ids = mesh_audit.array(src)
    xyz, tags, cells = packet(dump)
    token = identity(xyz, tags)
    assert len(planned) == len(xyz)
    assert token == identity(planned, ids), 'Triangle positions, winding or material codes changed'
    print('Godot readback matches NPZ', cells, 'cells', len(xyz), 'triangles')
    paint = mesh_audit.compute(xyz[tags == 5], xyz[tags == 8])
    mesh_audit.report(paint)
    mesh_audit.check(paint)
    edge = kerb_audit.evaluate(xyz[np.isin(tags, [5, 3, 1, 0])], xyz[tags == 9])
    kerb_audit.check(edge)
    curb, toe, missing = edge
    return dict(triangle_sha256=token, cells=cells, triangles=len(xyz), paint=paint,
                kerb=curb, toe_min_m=toe.min(), toe_max_m=toe.max(),
                toe_uncovered_m=np.maximum(0, missing).sum())


if __name__ == '__main__':
    src, dump, result = map(Path, sys.argv[1:])
    summary = inspect(src, dump)
    with result.open('x') as f:
        f.write(json.dumps(summary, indent=2, allow_nan=False, default=lambda x: x.item()) + '\n')
