"""Isolate a physical course edit. Use three fresh profiles and the same GT driver.

Write step, nearest station, car.global_position, car.velocity and rotation.y
each tick immediately before driver.drive, as comma-separated values prefixed
by T. Condition B uses the new source with only TrackBuilder._collision from A.
Only the summaries and digests are retained alongside the evidence.
"""
from hashlib import sha256
from pathlib import Path
import json
import math
import sys


def trace(p):
    rows=[r for r in p.read_bytes().splitlines() if r.startswith(b'T,')]
    values=[list(map(float,row.split(b',')[1:])) for row in rows]
    assert all(i==v[0] and len(v)==9 for i,v in enumerate(values))
    assert len(values)>12000
    return {'steps':len(values),'sha256':sha256(b'\n'.join(rows)).hexdigest()},values


def report(paths):
    (a,closed),(b,control),(c,opened)=map(trace,paths)
    assert a==b and closed==control and closed!=opened
    first=next((int(x[0]),int(x[1]),y[3]-x[3]) for x,y in zip(closed,opened) if x[2:5]!=y[2:5])
    assert first[1]<50 and abs(first[-1])<1.e-4
    return dict(closed=a,all_new_but_old_collision=b,open=c,
                first_difference=dict(tick=first[0],index=first[1],height_m=first[-1]),
                greatest_synchronous_position_difference_m=max(
                    math.dist(x[2:5],y[2:5]) for x,y in zip(closed,opened)))


if __name__=='__main__':
    print(json.dumps(report([Path(p) for p in sys.argv[1:]]),indent=2))
