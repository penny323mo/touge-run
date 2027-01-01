"""Separate resource download completion from the pack write and render milestones."""
import json,statistics,sys
from pathlib import Path
base=Path(sys.argv[1])
assert (base/'runs.exit').read_text().strip()=='0'
for engine in ('webkit','chromium'):
 rows={'a':[],'b':[]}
 for leg in ['a1','b1','b2','a2']:
  d=json.loads((base/leg/(engine+'-quick.json')).read_bytes())
  assert not (d['errors'] or d['problems'])
  m=d['markers']
  delay=d['taps']['open']
  if d['capture']:
   print(leg,engine,'floor first only',m['floor']['picture']!=m['coachwork']['picture'],d['downloads'],d['mounts'][:2])
  else:
   prep,=[t for t,s in d['mounts'] if 'car_coupe:' in s]
   start,complete,bytes_=d['downloads'][0]
   ft=d['frames']
   dt=[b-a for a,b in zip(ft,ft[1:]) if b>=d['loaded']]
   data=[complete-start,prep-complete,m['coachwork']['submitted']-prep,m['coachwork']['submitted']-delay,
      m['coachwork']['callback']-d['taps']['mode'],max(dt),sum(max(d-33.34,0.) for d in dt)]
   rows[leg[0]].append(data)
   print(engine,leg,' '.join(str(round(n,1)) for n in data),int(bytes_))
 if rows['a']:
  for k,v in rows.items():print(engine,k,[round(statistics.median(vals),1) for vals in zip(*v)])
