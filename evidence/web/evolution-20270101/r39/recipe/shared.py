"""Account for transfers on the shared link, including the candidate we rejected."""
from launch import root, release, old, new, load, base
from statistics import median
from collections import Counter
import json


def check(label, files):
    path = root/'lab'/'shared'/label
    record = load(path/'result.json')
    build = old if label[0]=='a' else new
    discard = not release and label[0]=='b'
    car = record['run']
    assert record['expected']==car['commit']==build['commit'] and not record['errors']
    assert car['valid'] and car['track']=='TRK-18' and car['car']=='gt'
    assert car['speed']>40 and not car['hits']
    assert (path/'driving.png').stat().st_size>10000
    assert record['type']==('button' if label=='b3' else 'direct')
    assert record['query']==('?lang=zh' if label=='b3' else '?lang=zh&track=TRK-18&car=gt&time=night&weather=rain')
    marks = record['state']['marks']
    assert marks['engine']<marks['packs']<=marks['built']<=marks['warmed']<marks['driving']
    assert not {'failed','pack_cancelled','pack_error'}.intersection(marks)
    route = 'course_trk18.pck'
    game = base['before' if label[0]=='a' else 'after']['path']
    engine = game[:-4]+'.wasm'
    expected = [engine,game,'city.pck',route]
    records = record['log']
    asked = Counter(log[1] for log in records if log[0]=='request')
    assert asked == Counter(expected+([route] if discard else []))
    assert asked == Counter(f['name'] for f in files)
    assert asked == Counter(x[1] for x in records if x[0]=='response' and x[3]==200)
    assert Counter(expected)==Counter(x[1] for x in records if x[0]=='requestfinished')
    assert [x[1] for x in records if x[0]=='requestfailed']==([route] if discard else [])
    wasted = [f for f in files if f['result']=='aborted']
    assert [f['name'] for f in wasted]==([route] if discard else [])
    delivered = {f['name']:f for f in files if f['result']=='done'}
    res = {item[0]:item for item in record['state']['resources']}
    assert set(res)==set(delivered)==set(expected)
    for key in expected:
        assert delivered[key]['sent_bytes']==res[key][3]>0
        assert res[key][1]<res[key][2]<=marks['packs']+2
        if key in base['packs']:
            assert res[key][4]==base['packs'][key][0]
    if release and label.startswith('b'):
        assert res[route][1] >= max(res[k][2] for k in (game,engine))-2
        assert delivered[route]['from_s']>=max(delivered[k]['to_s'] for k in (game,engine))
    return dict(id=label,version=record['version'],entry=record['type'],go_ms=marks['driving'],
                speed=car['speed'],course_requests=asked[route],
                sent_bytes=sum(f['sent_bytes'] for f in files),
                aborted_bytes=sum(f['sent_bytes'] for f in wasted))


def main():
    order = ['a1','b1','b2','a2']+(['b3'] if release else [])
    runs = [load('lab/shared/'+label+'/result.json')['log'] for label in order]
    assert all(max(e[2] for e in left) < min(e[2] for e in right) for left,right in zip(runs,runs[1:]))
    logs = load('lab/shared/server.json')
    result = {}
    for key, count in [('A',2),('B',3 if release else 2)]:
        size = 5 if not release and key=='B' else 4
        assert len(logs[key])==size*count
        rows = [check(key.lower()+str(i+1),logs[key][i*size:(i+1)*size]) for i in range(count)]
        result[key] = dict(runs=rows,median_direct_ms=median(r['go_ms'] for r in rows if r['entry']=='direct'))
    assert len({row['version'] for group in result.values() for row in group['runs']})==1
    print(json.dumps(result,indent=2))


if __name__=='__main__':
    main()
