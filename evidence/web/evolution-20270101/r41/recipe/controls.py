"""Recheck the matched runtime captures, real finish button, transfers and video."""
from pathlib import Path
import argparse
import hashlib
import json
import struct
import subprocess
from check_policy import check


def read(path):
    return json.loads(path.read_bytes())


def names(directory):
    return {path.stem for path in directory.glob('*.json')}


def video(path):
    stream, = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries',
        'stream=codec_name,width,height,r_frame_rate,nb_frames,duration', '-of', 'json', path]))['streams']
    return dict(sha256=hashlib.sha256(path.read_bytes()).hexdigest(), **stream)


def stills(root, old, new, reference=None):
    pairs = {}
    for group, count in [('mobile',24), ('desktop',6), ('compact',2), ('square',2), ('tall',2)]:
        prototype = group not in ('mobile', 'desktop')
        folder = root/'controls'/group
        first = (reference or root)/'controls'/group/('prototype' if prototype else 'before')
        last = folder/'after'
        keys = names(first)
        assert len(keys) == count and keys == names(last)
        for key in sorted(keys):
            label = group+'/'+key
            u, v = [read(d/(key+'.json')) for d in (first,last)]
            for field in ('key','query','engine','version','viewport','packs','errors'):
                assert u[field] == v[field], (label,field)
            assert not u['errors'] and 'failure' not in u and 'failure' not in v
            a,b = u['frame'],v['frame']
            for field in ('track','car','reverse','size','quality','line'):
                assert a[field] == b[field], (label,field,a[field],b[field])
            assert a['revision'] == old and b['revision'] == new
            # The untouched phone preset has a 3 MP budget at step zero.
            # The two tablet orientations reach it before native DPR 3.
            pixels = b['size'][0]*b['size'][1]
            scale = min(1.0, (3000000/pixels)**.5) if group == 'mobile' else 1.0
            assert abs(b['quality']['render_scale'] - scale) < 1.e-6, (label,scale)
            assert b['quality']['msaa'] == 2 and b['quality']['fx']
            width, height = v['viewport']['width'], v['viewport']['height']
            for parent,frame in ((first,a),(last,b)):
                with (parent/(key+'.png')).open('rb') as f:
                    head = f.read(24)
                assert head.startswith(b'\x89PNG') and struct.unpack('>II',head[16:]) == (width,height)
                assert not frame['race']['valid'] and frame['telemetry']['wall_hits'] == 0
                assert frame['telemetry']['speed_kmh'] < 1
            assert bool(a['place']) == prototype
            if key == 'regular':
                assert not b['place'] and b['track'] == 'TRK-01'
            else:
                assert b['place']['current'] and b['place']['next'] and b['place']['metres'] > 0
            if prototype:
                assert a['place'] == b['place']
            diff = max(abs(x-y) for x,y in zip(a['telemetry']['pos'],b['telemetry']['pos']))
            assert diff < 0.06, (label,diff)
            pairs[label] = dict(viewport=[width,height], canvas=b['size'], scale=b['quality']['render_scale'], position_error_m=round(diff,3),
                                track=b['track'], reverse=b['reverse'], place=b['place'])
    return pairs


def finishes(root, old, new, reference=None):
    folder = root/'controls/continuation'
    failed = read((reference or root)/'controls/continuation/before/17-zh-fwd.json')
    assert failed['failure'] and failed['arrival']['build'] == old
    assert failed['arrival']['track'] == 'TRK-01'
    result = {}
    for key in ('15-en-fwd','16-zh-rev','17-zh-fwd','18-en-rev'):
        sample = read(folder/'after'/(key+'.json'))
        start,finish,exit_frame = [sample[k] for k in ('original','finish','arrival')]
        assert not sample['errors'] and 'failure' not in sample
        assert all(s['build'] == new for s in (start,finish,exit_frame))
        assert finish['race']['phase'] == 'FINISHED' and not finish['race']['valid']
        assert not finish['place'] and not finish['race']['new_record']
        assert start['track'] == finish['track'] == 'TRK-'+key[:2]
        dest = str(15+(int(key[:2])-14)%4)
        assert sample['expected'] == exit_frame['track'] == 'TRK-'+dest
        assert start['car'] == exit_frame['car'] == 'gt'
        assert start['reverse'] == exit_frame['reverse'] == key.endswith('rev')
        assert exit_frame['race']['phase'] == 'RUNNING' and exit_frame['kmh'] > 20
        assert exit_frame['place']['current']
        assert sample['courses'] == [['course_trk'+key[:2]+'.pck','before'],['course_trk'+dest+'.pck','after']]
        result[key] = dict(track=exit_frame['track'], kmh=exit_frame['kmh'], place=exit_frame['place'])
    return result


def downloads(root, new):
    result = {}
    c = root/'controls'
    for case in ('pending','cancel','packed','menu-pending','menu-cancel','menu-packed','retry'):
        s = read(c/'download'/(case+'.json'))
        assert not s['errors'] and 'failure' not in s
        menu = case.startswith('menu-')
        times = 0 if menu else 2 if case == 'retry' else 1
        assert s['requests'] == ['course_trk17.pck'] + ['course_trk18.pck']*times
        status = s['final']
        if not menu:
            assert status['build'] == new
        if case == 'retry':
            assert status['phase'] == 'RUNNING' and status['track'] == 'TRK-18'
            assert status['kmh'] > 20 and 'pack_error' in status['marks']
            result[case] = dict(kmh=status['kmh'])
        else:
            assert 'pack_cancelled' in status['marks']
            assert s['lag'] == s['closed']-s['pressed'] and 0 <= s['lag'] < 5000
            result[case] = dict(close_ms=s['lag'])
    for case in ('city','swap','deadline','stop'):
        s = read(c/'startup'/(case+'.json'))
        assert not s['errors'] and 'failure' not in s
        if case == 'stop':
            assert 'pack_cancelled' in s['marks'] and s['requests'] == ['course_trk17.pck']
        else:
            assert s['result']['track'] == 'TRK-18' and s['result']['speed'] > 38
    for case in ('retry','truncated','cancel'):
        s = read(c/'direct'/(case+'.json'))
        assert not s['errors'] and 'failure' not in s
        if case == 'cancel':
            assert s['seen'] == ['cancel']
        else:
            assert s['seen'] == [case,'full'] and s['result']['rev']
            assert s['result']['id'] == 'TRK-18' and s['result']['kmh'] >= 35
    return result


def moving(root, old, new):
    folder = root/'film/anchors'
    before, after = [read(folder/(tag+'.json')) for tag in ('before','after')]
    assert before['query'] == after['query'] and before['screen'] == after['screen']
    offsets = read(folder/'alignment.json')
    for s,sha in ((before,old),(after,new)):
        assert not s['errors'] and s['expected'] == sha and s['scene'] == [sha,'TRK-16','gt',False,'day']
        assert s['packs'] == [['course_trk16.pck',200]]
        align = offsets[s['tag']]
        assert 0 < align['offset_s'] < (align['webm_frames']/25.0)-15
        a,b = align['anchors']
        assert abs(b['zero'] - a['zero']) < .40 and b['at_frame'] - a['at_frame'] > 300
        for stat,img in zip([a,b],s['anchors']):
            assert stat['mean_absolute_luma_error'] < 13 and img['max']-img['min'] < 300
            assert stat['race_time_interval_ms'] == [img['min'],img['max']]
            assert (folder/img['file']).is_file()
    assert not before['directions'] and len(after['directions']) == 3
    first,second,third = after['directions']
    assert first['next'] == second['name'] and second['next'] == third['name']
    assert first['t'] < second['t'] < third['t'] and third['kmh'] > 120
    film = video(root/'film/Seafront.mp4')
    assert film['codec_name']=='h264' and film['nb_frames']=='375'
    assert film['width']==844 and film['height']==880
    assert film['r_frame_rate']=='25/1' and float(film['duration'])==15.0
    return dict(video=film, transitions=after['directions'])


def review(root):
    old = read(root/'compare.json')['before']
    new = read(root/'compare.json')['after']
    assert new == read(root/'tests/native/summary.json')['commit']
    policy = root/'tests/policy'
    a,b,d = [read(policy/('policy-'+name+'.json')) for name in ('before','after','report')]
    assert check(a,b) == d and len(d)==16
    return dict(before=old, after=new, finishes=finishes(root,old,new),
                downloads=downloads(root,new), seafront=moving(root,old,new), shots=stills(root,old,new))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('--save', action='store_true')
    args = parser.parse_args()
    report = review(args.root)
    target = args.root/'controls/checks.json'
    if args.save:
        with target.open('x') as out:
            out.write(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    assert report == read(target)
    print(len(report['shots']), 'matched views,', len(report['finishes']), 'finishes,',
          len(report['downloads']), 'transfers, 4 prefetch and 3 direct recovery cases')
