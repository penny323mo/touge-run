"""Index the actual lossless site payload and retain links to both versions."""
from pathlib import Path
import json
import re
import sys

root=Path(__file__).resolve().parents[1]
site=Path(sys.argv[1])
url=sys.argv[2]
assert url=='https://penny323mo.github.io/touge-run/'
page=(site/'reflections.html').read_text()
raw=re.search(r'<script type="application/json" id="data">(.*?)</script>',page)
assert raw
data=json.loads(raw[1])
inventory=json.loads((site/'BUILD_MANIFEST.json').read_text())['r26_glass']
files={r['path']:r for r in inventory['files']}
captures=json.loads((root/'release/surfaces.json').read_text())
out=[]
for rec in data['pairs']:
    imgs=rec['photos']
    key=rec['id']
    sources=captures[key]
    row={'site':url+'reflections.html#'+key,'camera':rec['source'][0],
         'query':sources['query'],'size':rec['size']}
    for i,tag in enumerate(('before','after')):
        assert re.fullmatch('reflections/[0-9a-f]{20}\\.webp',imgs[i])
        row[tag]=dict(commit=data['builds'][i],file=url+imgs[i],png_sha256=sources['source_sha256'][i],
                      webp_sha256=files[imgs[i]]['sha256'])
    out.append(row)
(root/'test/plates.json').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')
