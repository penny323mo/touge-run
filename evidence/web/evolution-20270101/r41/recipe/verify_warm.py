"""Read-only review of WebGL shader variants. Observer timings are not FPS."""
import json
from pathlib import Path
import sys


def audit(parent):
    proof = {}
    for group in ('variant0','variant1'):
        records = {}
        for path in sorted((parent/group).glob('*.json')):
            probe = json.loads(path.read_bytes())
            assert probe['race']['time_ms'] >= 9000 and not probe['errors']
            live = [entry for entry in probe['programs'] if entry['phase']=='RUNNING']
            covered = []
            for entry in probe['programs']:
                # The sampled building program contains the wall lighting,
                # corner glazing and shaded-slope bounce paths.
                if not {'m_sky_fill','m_open_side','m_wall','m_paving_fill'} <= set(entry['symbols']):
                    continue
                def active(kind):
                    return '#define DISABLE_LIGHT_'+kind not in entry['flags']
                if active('SPOT'):
                    covered.append([entry['phase'],entry['at'],active('OMNI')])
            if group=='variant1':
                assert not live, path
                if '-rain-' in path.name:
                    assert {v[2] for v in covered} == {True, False}, path
            elif '-rain-' in path.name:
                assert live and len(live) == sum(v[0]=='RUNNING' for v in covered)
            records[path.stem] = dict(programs=len(probe['programs']), version=probe['build'],
                                      running=len(live), spot_phase_ms_omni=covered)
        assert len({r['version'] for r in records.values()})==1
        proof[group] = records
    a,b = proof.values()
    assert {'chromium-rain-fwd','chromium-rain-rev','webkit-rain-fwd','chromium-clear-fwd'} <= a.keys() <= b.keys()
    for key in a:
        assert a[key]['version'] != b[key]['version']
    return proof


if __name__ == '__main__':
    print(json.dumps(audit(Path(sys.argv[1])),indent=2))
