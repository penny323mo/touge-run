"""Verify lens extents and find each centre independently of the Godot mesh split."""
from pathlib import Path
import numpy as np
import sys, json
source, destination = map(Path, sys.argv[1:])
data = np.load(source)
mask = data["c"][:, 3] == 5
p = data['p'][mask]
faces = mask[data['i'].reshape(-1, 3)]
assert (faces.max(axis=1)==faces.min(axis=1)).all()
chunks = np.split(p[p[:,0].argsort()], np.flatnonzero(np.diff(np.sort(p[:,0])) > 2.)+1)
assert len(chunks) == 21 and int(faces.sum()) == 21 * 36
assert all(len(one)==24 and np.allclose(np.ptp(one,axis=0),[.53,.26,.53],atol=.0001) for one in chunks)
centres = np.array([(v.min(axis=0)+v.max(axis=0))*.5 for v in chunks])
pitch = np.linalg.norm(np.diff(centres[:,[0,2]],axis=0),axis=1)
assert pitch.min() > 15 and pitch.max() < 30
print(len(centres),p.shape,int(faces.sum()),pitch.min(),pitch.max())
destination.write_text(json.dumps(centres.tolist(),indent=2)+'\n')
