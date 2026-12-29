import json
from pathlib import Path
e=Path(__file__).resolve().parents[1]
m=json.loads((e/'ship/web/BUILD_MANIFEST.json').read_text())['build_sha256']
start=json.loads((e/'public/launcher.json').read_text())
assert start['sha']==m and not start['errors']
print('launch',start['moving']['speed'],start['restart']['phase'])
for tag in ['second','turn','rain']:
 a,b=[json.loads((e/k/(tag+'.json')).read_text()) for k in ['new','public']]
 assert a['sha']==b['sha']==m and a['query']==b['query'] and not b['errors']
 for k in ['pos','q','canvas','track','speed','build']:
  assert a['a'][k]==b['a'][k],(tag,k)
 print('MATCH',tag,b['a']['pos'])
