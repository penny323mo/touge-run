"""Recompute the racing and recording evidence from the saved R39 artifacts."""
from launch import archive, root, release, old, new, base, load
import hashlib
import json
import subprocess
import sys

history = archive.parents[1]/'evolution-20261231'
sys.path.insert(0,str(history/'r38/recipe'))
sys.path.insert(0,str(history/'r37/recipe'))
from startup import stages
from start_cost import examine
from web_pairs import check


def races():
    road = root/'road'
    versions = load('road/builds.json')
    for key, version in [('a',old),('b',new)]:
        assert versions[key]==[version[k] for k in ('build_sha256','commit','built_utc')]
    runs = check(road,'harbour','harbourWet')
    assert runs==load('road/laps.json')
    starts, intervals = {}, {}
    for engine, scene in [('webkit','harbour'),('chromium','harbourWet')]:
        for leg, row in runs[engine].items():
            path = road/engine/leg
            key = engine+'/'+leg
            starts[key] = stages(path/(scene+'.json'))
            intervals[key] = examine(path,scene)
            assert row['game']==starts[key]['build']==intervals[key]['build']
            if leg.startswith('b'):
                assert not intervals[key]['link_at'] and not intervals[key]['compile_at']
                assert row['quality_held'] and row['pacing_gate']
    assert starts==load('road/startup.json')
    assert intervals==load('road/start.json')
    print('Rechecked',len(starts),'complete laps')


def video():
    path = root/'film'
    before, after = load('film/before.json'), load('film/after.json')
    assert before['query']==after['query']=='?lang=zh&track=TRK-18&car=gt&time=night&weather=rain&auto=1&ghost=0'
    assert before['browser']==after['browser']
    for tag,record,build,which in [('before',before,old,'before'),('after',after,new,'after')]:
        assert record['expected']==build['commit'] and not record['errors']
        assert record['data']['ms']>=29500
        targets=[base[which]['path'],'city.pck','course_trk18.pck']
        assert sorted(record['files'])==sorted([k,200,'gzip'] for k in targets)
        assert (path/(tag+'.png')).stat().st_size>10000
    assert 'packs' not in before['data']['marks']
    car=after['data']
    assert car['build']==new['commit'] and car['track']=='TRK-18' and car['phase']=='RUNNING'
    assert car['speed']>40 and not car['hits'] and not car['valid']
    if release:
        assert load('film/checksums.json')=={
            f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in path.iterdir()
            if f.name!='checksums.json' and f.is_file()}
        for tag in ['before','after']:
            raw=json.loads(subprocess.check_output([
                'ffprobe','-v','error','-show_entries','format=duration:stream=codec_name,r_frame_rate,width,height',
                '-of','json',path/(tag+'.webm')]))
            assert raw['streams']==[dict(codec_name='vp9',width=844,height=390,r_frame_rate='25/1')]
            assert float(raw['format']['duration'])>=28+float((path/(tag+'.off')).read_text())
    metadata=json.loads(subprocess.check_output([
        'ffprobe','-v','error','-show_entries','stream=width,height,codec_name,avg_frame_rate,duration,nb_frames',
        '-of','json',path/'C1.mp4']))
    assert metadata['streams']==load('film/format.json')['streams']==[
        dict(codec_name='h264',width=844,height=880,avg_frame_rate='25/1',duration='28.000000',nb_frames='700')]
    print('Rechecked film metadata and runs',old['commit'][:8],new['commit'][:8])


if __name__=='__main__':
    video()
    races()
