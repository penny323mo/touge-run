"""Verify simulated finish input and named destination in the actual WebKit trace."""
from pathlib import Path
import json
import sys

d = json.loads(Path(sys.argv[1]).read_bytes())
assert d['key']=='17-zh-fwd' and '&s=11050' in d['query'] and not d['errors']
early = d["original"]
assert early['track']=='TRK-17' and early['race']['phase']=='RUNNING'
place = early.get('place')
assert place, "Running at Shek Kong without a location or the remaining distance to the flag"
assert place['current']=='\u77f3\u5d17' and place['next']=='\u7d42\u9ede',place
assert place['metres']==300 and abs(place['target_m']-11344.38)<.5,place
assert not d['finish'].get('place')
r = d["arrival"]
assert r['track']=='TRK-18' and r['place']['current']=='\u829d\u516c\u5712'
assert r['place']['next']=='\u4e00\u4e4b\u6a4b'
assert d['courses']==[['course_trk17.pck','before'],['course_trk18.pck','after']]
print(early['track'],place,r['track'],r['place'])
