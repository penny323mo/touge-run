"""Check sensitive recording invariants using modified in-memory copies only."""
from pathlib import Path
import copy,json,sys
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root.parents[3]/'tools'))
from package_lap import validate,read
src=[read(root/'film'/f) for f in ('telemetry.json','capture-build.json','chapters.json')]
validate(*src)
for case,edit in [
 ('gap',lambda r,b,c:r['trace'].pop(60)),
 ('contact',lambda r,b,c:r['trace'][32].update(hits=1)),
 ('reset',lambda r,b,c:r['trace'][60].update(resets=3)),
 ('wrong version',lambda r,b,c:b.update(built_utc='')),
 ('leaderboard',lambda r,b,c:r['race'].update(valid=True)),
 ('chapter time',lambda r,b,c:c[-1].update(at=0)),
 ('missing chapter',lambda r,b,c:c.pop())]:
 data=copy.deepcopy(src)
 edit(*data)
 if case=='gap':
  del data[0]['trace'][61:70]
 try:validate(*data)
 except (ValueError,RuntimeError,AssertionError,SystemExit) as e:print(case,'rejected',str(e))
 else: raise AssertionError(case)
