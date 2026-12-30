"""Compare full WebKit laps. The built-in pacer laps are not record attempts."""
from pathlib import Path
import json,sys
root = Path(__file__).resolve().parents[1]
passed = True
for event in ('macau', 'guiaWet'):
    before, after = [json.loads((root/k/(event+'.json')).read_text()) for k in sys.argv[1:]]
    for key in ['track','car','canvas','engine','browser','query','first','final']:
        assert before[key] == after[key], key
    for run in [before,after]:
        assert not run['errors'] and run['race']['phase'] == 'FINISHED'
        assert run["wallHits"] == 0 and run["race"]["valid"] is False
        assert all(s[1]["render_scale"] == 1 for s in run["scales"])
        assert run['first'] == run['final'] and run['first']['msaa'] == 1
        assert run['track'] == 'TRK-15' and run['canvas'] == [2532,1170]
        print(event, run['build'], run['measure'], len(run['trace']['linkProgram']), 'links')
    m = after['measure']
    passed &= m['low1FPS'] >= 40 and m['p95'] <= 21 and m['p99'] <= 25 and m['over50'] == 0 and not after['trace']['linkProgram']
if not passed:
    raise SystemExit('Budget missed, inspect pacing and repeat.')
