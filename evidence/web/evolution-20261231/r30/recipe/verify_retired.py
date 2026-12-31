"""Verify deployed game, fallback and public retirement of the original MP4 paths."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import subprocess as sp
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[5]/'tools'))
from package_streets import release_tag
root=Path(__file__).resolve().parents[1]
old=json.loads((root.parent.parent/'evolution-20261230/r27/pages/manifest.json').read_text())
new=json.loads((root/'pages/manifest.json').read_text())
base='https://penny323mo.github.io/touge-run/'
tag=release_tag(new)
previous=release_tag(json.loads((root.parent.parent/'evolution-20261230/r28/pages/manifest.json').read_text()))
assert previous==new['previous_runtime']
assert {row['path'] for row in new['files'] if row['path'].endswith('.wasm')}=={tag+'.wasm',previous+'.wasm'}
assert all(not re.search(r'\.(?:webm|mov|mp4)$',r['path'],re.I) for r in new['files'])
movie=[f for f in old['files'] if f['path'].endswith('.mp4')]
assert len(movie)==14 and sum(r['bytes'] for r in movie)==366763730
assert all(re.fullmatch(r'(?:[a-z]+/)?[a-z0-9-]+\.mp4',r['path']) for r in movie)
def check(row):
    target=row['path']
    http=sp.check_output(['curl','-sSI','-o','/dev/null','--max-time','30','-w','%{http_code}',base+target],text=True)
    return {'path':target,'previous_bytes':row['bytes'],'status':int(http)}
head=sp.check_output(['curl','-fsS','--compressed','--max-time','30',base],text=True)
assert '"executable":"'+tag+'"' in head
with ThreadPoolExecutor(4) as pool: files=list(pool.map(check,movie))
report=dict(site=base,current=tag,fallback=previous,removed=files)
(root/'pages/retired.json').write_text(json.dumps(report,indent=2)+'\n')
print(tag,'previous',previous,'retired',sum(i['status'] in (404,410) for i in files),'of',len(files))
assert all(i['status'] in (404,410) for i in files)
