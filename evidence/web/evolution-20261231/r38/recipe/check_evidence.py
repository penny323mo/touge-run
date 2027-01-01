"""Read-only audit of retained R38 evidence, without a graphics device.
Run from any directory with python3 -B. The game tree is checked separately.
"""
import json
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOOK = ROOT / 'look'


def load(path):
    return json.loads(path.read_bytes())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check():
    motion = load(LOOK/'motion.json')
    versions = [motion['before'], motion['after']]
    assert versions[0] != versions[1]
    packs = load(LOOK/'packs.json')
    for label, version in zip(('before','after'),versions):
        assert packs[label]['commit'] == version
    assert packs['before']['font'] == packs['after']['font']
    assert packs['after']['previous'] == packs['before']['pack']
    assert len(packs['changed']) == 7
    stills = load(LOOK/'stills.json')
    views = load(LOOK/'views.json')
    assert views['builds'] == versions and len(views['comparisons']) == 72
    all_shots = {}
    for group in [views['comparisons'],load(ROOT/'geometry/kerb_views.json'),
                  load(ROOT/'geometry/away.json')['comparisons']]:
        assert not set(all_shots).intersection(group)
        all_shots.update(group)
    assert len(all_shots)==107
    assert sorted(row['matched'] for row in motion['comparisons'].values()) == [90,285,435]
    for stem, record in motion['comparisons'].items():
        old, new = [load(LOOK/'metadata'/name/'run.json') for name in stem.split(':')]
        assert [p['build']['commit'] for p in (old,new)] == versions
        assert all(p['control']==[5,5] and not p['hits'] and not p['resets'] for p in (old,new))
        assert len(old['frames'])==len(new['frames'])==record['matched']
        assert all(a[:-1]==b[:-1] for a,b in zip(old['frames'],new['frames']))
    for photo,row in stills.items():
        p = LOOK/photo
        label = p.parent.name
        assert label in ('before','after')
        assert digest(p)==row['file']
        if row['kind']=='survey':
            assert all_shots[p.stem][label] == row['file']
            series = 'r37' if label=='before' else 'r38'
            meta = load(LOOK/'metadata'/series/(p.stem+'.json'))
            assert meta['scene']['commit'] == motion[label] and meta['hash']==row['file']
        else:
            meta = load(LOOK/'metadata'/row['log']/'run.json')
            assert meta['build']['commit']==motion[label]
            assert meta['frames'][row['frame']][-1]==row['file']
    assert len(stills)==44
    for label in ['before','after']:
        assert {f.name for f in (LOOK/label).glob('*.png')} == {Path(p).name for p in stills if p.startswith(label+'/')}
    for file in (ROOT/'test/routes').glob('*/*.png'):
        row = load(ROOT/'geometry/repeat.json')[file.stem]
        assert digest(file)==row[file.parent.name]
    video = load(LOOK/'video.json')
    assert digest(ROOT/'Salisbury.mp4')==video['sha256']
    assert len(video['streams'])==1 and video['streams'][0]['nb_frames']=='720'
    laps = load(ROOT/'laps/results.json')
    assert laps['builds']==versions and len(laps['comparisons'])==7
    assert sum(v['ticks'] for v in laps['comparisons'].values())==46538
    for case, pair in laps['comparisons'].items():
        for label in ['before','after']:
            record = load(ROOT/'laps'/case/(label+'.json'))
            assert record['build']['commit']==motion[label]
            assert record['trace_sha256']==pair['trace_sha256']
            assert record['finished'] and not record['hits'] and not record['resets']
    lamps=load(ROOT/'geometry/verified.json')
    assert lamps['passed'] and lamps['anchors']==21 and not lamps['outside_13m']
    bark=load(ROOT/'geometry/bark.json')
    for view, frame in bark.items():
        name='TRK-16-night-rain-'+view.split('/')[0]
        for i, sha in enumerate(frame['diagnostic_sha256']):
            assert digest(ROOT/'lighting/diagnostic'/(name+'-id%d.png'%i))==sha
        lower=frame['samples']['lower']
        assert lower['frames']['final']['sha256']==digest(LOOK/'after'/(name+'.png'))
        for edition in ['k5','k6','k8']:
            src=ROOT/'lighting'/(edition+'-'+view.split('/')[0]+'.png')
            assert lower['frames'][edition]['sha256']==digest(src)
    rev=bark['rev-685']['samples']['lower']
    assert 9 <= rev['frames']['final']['p10_median_p90'][1] <= 25
    assert rev['frames']['final']['under6'] < rev['pixels']*.5
    assert load(ROOT/'geometry/printed.json')['triangle_sha256']==load(ROOT/'geometry/extent.json')['triangle_sha256']
    print('44 originals, 810 paired frame records, 7 paired races, movie, control samples and masks checked.')


if __name__ == '__main__':
    check()
