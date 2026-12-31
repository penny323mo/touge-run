"""Compare decoded Godot geometry, not just the pre-bake dimensions."""
from pathlib import Path
import hashlib
import json
import sys

import numpy as np
from proportion import ROOT, c, evaluate, trial


def survey(folder, predicted):
    def buf(key, dim=3, fmt='<f4'):
        return np.fromfile(folder/(key+'.bin'),fmt).reshape(-1,dim)
    p,n,i,col,uv,uv2=(buf('p'),buf('n'),buf('i',3,'<i4'),buf('c',4),buf('uv',2),buf('uv2',2))
    ys=p[i,1]
    assert not ((ys.max(1)>22.151)&(ys.min(1)<22.149)).any()
    lids=(ys.min(1)>=22.149)&(n[i[:,0],1]>.99)
    mask=(ys.max(1)<=22.151)&((ys.min(1)<22.149)|lids)
    assert (mask&lids).sum()==2 and mask.sum()==9096
    # The original mesh has no UV buffer. The tower needs one for its
    # windows. The old block must still sample exactly the default (0,0).
    assert not len(uv2) and (not len(uv) or not np.any(uv[i[mask]]))
    assert abs(p[:,1].max()-79.90)<.001
    kept={tag:hashlib.sha256(a[i[mask]].tobytes()).hexdigest()
          for tag,a in [('position',p),('normal',n),('colour',col)]}
    def nearest(q):
        delta=np.linalg.norm(p-q,axis=1)
        return p[delta.argmin()].astype(float)
    actual=np.stack([nearest(q) for q in predicted])
    error=np.linalg.norm(actual-predicted,axis=1)
    assert max(error[:3])<.20 and max(error[3:])<.002
    for row in actual[:3]:
        assert abs(row[1]-79.9)<.001
    return dict(kept=kept,triangles=len(i),podium_triangles=int(mask.sum()),
                corners=actual.round(5).tolist(),fitted_delta_m=error.round(5).tolist(),
                projections=evaluate(actual))


if __name__=='__main__':
    before,after=map(Path,sys.argv[1:])
    old=survey(before,c.HOTEL[:,:3])
    new=survey(after,trial(-.5,2.5,0,0))
    assert old['kept']==new['kept']
    for key,v in new['projections'].items():
        baseline=old['projections'][key]
        assert v['rms']<baseline['rms'] and v['roof']<baseline['roof']
        assert v['coping']==baseline['coping'] and v['base']==baseline['base']
        print(key,baseline['rms'],v['rms'],baseline['roof'],v['roof'])
    (ROOT/'test/geometry.json').write_text(json.dumps(dict(old=old,new=new),indent=2)+'\n')
