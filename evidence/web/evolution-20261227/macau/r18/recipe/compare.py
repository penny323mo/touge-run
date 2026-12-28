import json
from pathlib import Path
root=Path(__file__).resolve().parents[1]
a,b=[json.loads((root/k/'macau.json').read_text()) for k in ('orig','new')]
for k in ['track','car','canvas','engine','browser','query','first','final']:
 assert a[k]==b[k],k
for o in [a,b]:
 assert not o['errors'] and o['race']['phase']=='FINISHED'
 assert all(s[1]['render_scale']==1 for s in o['scales'])
 print(o['build'],o['measure'],o['canvas'])
m=b['measure']
assert m['low1FPS']>=40 and m['p95']<=21 and m['p99']<=25
