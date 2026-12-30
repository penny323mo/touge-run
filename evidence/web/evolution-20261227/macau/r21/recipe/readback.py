"""Compare the GitHub Pages release with the original R21 WebKit cameras."""
import json
from pathlib import Path
e = Path(__file__).resolve().parents[1]
live = e / 'pages-final'
m = json.loads((live / 'manifest.json').read_text())
start = json.loads((live / 'launcher.json').read_text())
assert start['sha'] == m['build_sha256'] and not start['errors']
assert start['start']['track'] == 'TRK-15' and start['moving']['speed'] > 42
assert start['restart']['phase'] == 'COUNTDOWN'
for pack in ['city', 'course_trk15']:
    assert any(p.endswith('/' + pack + '.pck') for p in start['packs'])
print('launch', start['moving']['speed'], start['restart']['phase'])
for tag in ['second', 'turn', 'rain']:
    a, b = [json.loads((folder / (tag+'.json')).read_text()) for folder in [e/'new', live]]
    assert a['sha'].startswith('5fb86770') and b['sha'] == m['build_sha256']
    assert a['query'] == b['query'] and not b['errors']
    for k in ['pos','q','canvas','track','speed','build']:
        assert a['a'][k] == b['a'][k], (tag, k)
    print('MATCH', tag, b['a']['pos'])
