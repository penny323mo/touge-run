"""Separate the collision A/B from build reproducibility. Times are milliseconds."""
from pathlib import Path
import json
import re
import sys


def runs(p):
    result={}
    for m in re.finditer(r'^RUN (\S+) (\w+) time (\d+) valid true splits \[(\d+), (\d+)\] hits 0 resets 0 max step 1 min lateral margin (\S+)$',p.read_text(),re.M):
        track,car,lap,first,second,margin=m.groups()
        key=track+'/'+car
        assert key not in result
        result[key]=dict(timing=[int(first),int(second),int(lap)],clearance=float(margin))
    assert set(result)=={t+'/'+c for t in ['TRK-15','TRK-15-REV'] for c in ['gt','tofu']}
    return result


if __name__=='__main__':
    ref,candidate,clean,output=map(Path,sys.argv[1:])
    a,b,c=map(runs,[ref,candidate,clean])
    assert b==c,'clean build must reproduce every candidate lap and clearance'
    data={}
    for key,old in a.items():
        new=c[key]
        dt=[y-x for x,y in zip(old['timing'],new['timing'])]
        dx=new['clearance']-old['clearance']
        assert max(map(abs,dt))<=17 and abs(dx)<.005 and new['clearance']>1.,(key,dt,dx)
        data[key]=dict(previous=old,current=new,delta_ms=dt,clearance_change_m=dx)
    print('reproduced',len(data),'runs',max(abs(v) for r in data.values() for v in r['delta_ms']),'ms worst split')
    output.write_text(json.dumps(data,indent=2)+'\n')
