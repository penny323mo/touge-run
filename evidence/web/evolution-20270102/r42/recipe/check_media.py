"""Compare both time-stepped TRK-16 recordings before compression.

Capture hash differences on their own cannot establish visibility. Save
projected figure bounds and a small set of full frames for human inspection.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct


HERE = Path(__file__).resolve().parent
SIZE = (1584, 732)
CUT = 150
KEEP = (20, 75, 125)


def read(name):
    return json.loads(name.read_bytes())


def png(file, digest):
    data = file.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",data[16:24]) == SIZE
    assert hashlib.sha256(data).hexdigest() == digest, file


def match(meta, revision, track='TRK-16'):
    assert track in ('TRK-15','TRK-16') and meta['track'] == track
    assert len(revision) == 40 and meta['scene']['commit'] == revision
    assert not meta['scene']['dirty'] and meta['scene']['mode'] == 'release'
    assert meta['size'] == str(SIZE) and meta['msaa'] == 2  # Viewport.MSAA_4X
    assert meta['scene']['godot'].startswith('4.7.2')


def stills(root, revisions, groups):
    shots = {}
    for mode, stations in groups.items():
        time, weather, direction = mode.split('-')
        for station in stations:
            key = f'TRK-16-{mode}-{station}'
            views = []
            for label, revision in zip(('before','after'), revisions):
                prefix = root/label/key
                view = read(prefix.with_suffix('.json'))
                match(view, revision)
                assert view['scale'] == 1. and view['fov'] == 58.
                assert view['time'] == time and view['weather'] == weather
                assert view['reverse'] == (direction == 'rev')
                assert view['walkers'] == (label == 'after')
                png(prefix.with_suffix('.png'), view['hash'])
                views.append(view)
            a,b = views
            assert a.keys() == b.keys()
            for field in a.keys() - {'hash','walkers','scene'}:
                assert a[field] == b[field], (key, field)
            shots[key] = [a['hash'], b['hash']]
    assert len(shots) == 29
    for label in ('before','after'):
        assert {p.stem for p in (root/label).glob('*.png')} == shots.keys()
    return shots


def projection(people):
    # Only a screening aid. These boxes can also be fully behind scenery.
    boxes = []
    for group, actor, x, y, u, v, phase, drive, turn in people:
        assert group in ('Pavement0','Pavement1','Pavement2')
        assert 0 <= actor < {'Pavement0':3, 'Pavement1':5, 'Pavement2':2}[group]
        assert 0 <= phase <= 1 and -1 <= turn <= 1
        if 0 < x < SIZE[0] and 0 < v < SIZE[1] and y > 0:
            boxes.append([group,actor,round(x),round(y),round(u),round(v),round(y-v,2)])
    return boxes


def footage(root, revisions, shots, saved):
    films = {}
    for shot in shots:
        folder = shot['folder']
        films.setdefault(folder,[]).append(shot)
    assert set(films) == {'sun','night','kerb','return'}
    compare = []
    for folder,cuts in films.items():
        pair = []
        for suffix,revision in zip('ab',revisions):
            path = root/'film'/(folder+'-'+suffix)
            meta = read(path/'run.json')
            match(meta, revision)
            assert meta['physics_hz'] == 60 and meta['fps'] == 30
            assert meta['render_scale'] == 1.0 and meta['paint'] == 0 and meta['car'] == 'gt'
            assert meta['control'] == [5,5] and meta['hits'] == meta['resets'] == 0
            assert meta['fields'] == ['frame','tick','cut','progress_m','kmh','vehicle','camera',
                                       'fov','brake','body','sha256']
            rows = meta['samples']
            assert len(rows) == CUT*len(cuts)
            assert len(meta['walkers']) == (len(rows) if suffix=='b' else 0)
            for i, row in enumerate(rows):
                cut = cuts[i//CUT]
                assert cut['start'] == i//CUT
                assert meta['reverse'] == cut['reverse']
                assert meta['mode'] == ('survey' if cut['survey'] else 'race')
                assert meta['weather'] == ('rain' if cut['rain'] else '')
                assert meta['time'] == ('night' if cut['rain'] else 'day')
                assert row[0] == i and int(row[2]) == cut['road']
                if i%CUT:
                    assert row[1] == rows[i-1][1]+2
                if not saved or i%CUT in KEEP:
                    png(path/f'{i:04d}.png',row[-1])
            pair.append(rows)
        a,b = pair
        for old,new in zip(a,b):
            assert old[:-1] == new[:-1], (folder,old[0],old[:-1],new[:-1])
        for n,cut in enumerate(cuts):
            first = n*CUT
            frames = b[first:first+CUT]
            candidates = [projection(frame) for frame in meta['walkers'][first:first+CUT]]
            tall = [max((box[-1] for box in frame),default=0) for frame in candidates]
            assert sum(t>=10 for t in tall) >= 12, (folder,first,'too distant')
            # Disclose all frames, even where an occluder blocks the sidewalk.
            diff = [a[i][-1] != b[i][-1] for i in range(first,first+CUT)]
            compare.append(dict(folder=folder, start=first, matched=CUT, differing_hashes=sum(diff),
                progress_m=[round(row[3],2) for row in (frames[0],frames[-1])],
                kmh=[round(fn(row[4] for row in frames),2) for fn in (min,max)],
                frames_with_projected_height_20px=sum(t>=20 for t in tall),
                projected_max_px=max(tall), projected_peak_frame=first+tall.index(max(tall)),
                saved_projections={str(first+k):candidates[k] for k in KEEP}))
    assert sum(v['matched'] for v in compare) == 750
    return compare


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('root', type=Path)
    cli.add_argument('before')
    cli.add_argument('after')
    cli.add_argument('--archived',action='store_true')
    args = cli.parse_args()
    assert args.before != args.after
    revisions = [args.before,args.after]
    plan = read(HERE/'locations.json')
    rows = stills(args.root,revisions,plan['stills'])
    film = footage(args.root,revisions,plan['motion'],args.archived)
    print(json.dumps(dict(before=args.before,after=args.after,stills=rows,motion=film),indent=2))
