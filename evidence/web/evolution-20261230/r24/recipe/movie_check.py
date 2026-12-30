"""Inspect timestamps on the original single-take MediaRecorder output before packaging."""
from pathlib import Path
import json,sys,subprocess,math
f=Path(sys.argv[1])
data=json.loads(f.with_suffix('.json').read_text())
ts=sorted(map(float,subprocess.check_output(['ffprobe','-v','error','-select_streams','v','-show_entries','packet=pts_time','-of','csv=p=0',f],text=True).splitlines()))
ints=sorted(round((b-a)*1000,2) for a,b in zip(ts,ts[1:]))
result=dict(name=f.name,n=len(ts),max_ms=max(ints),p99_ms=ints[int(len(ints)*.99)],over50=sum(x>50 for x in ints),elapsed_ms=data["duration"],build=data["build"],race=data["race"]["phase"],penalty_ms=data['race']['penalty_ms'])
print(result)
f.with_suffix(".quality.json").write_text(json.dumps(result,indent=2)+"\n")
assert len(ts)>=data["duration"]*.052 and result["p99_ms"]<=25 and result["over50"]==0
