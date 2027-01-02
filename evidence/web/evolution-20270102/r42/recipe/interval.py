"""Describe a reviewer-chosen interval using every original compositor frame.
E.g. python3 -B interval.py <pass.cjs folder> <output folder> SHA 270 312
This checks capture continuity. Visibility is a separate human judgement.
"""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil
from motion import pick


def interval(src, out, sha, first, last):
    run, sequence = pick(src,sha,'night')
    assert 0 <= first < last < len(sequence)
    stamps = sorted(run['frames'], key=lambda frame: frame['epoch'])
    low,high = [run['sync']['source_index'][i] for i in (first,last)]
    group = stamps[low:high+1]
    assert group[0]['name'] == sequence[first].name
    assert group[-1]['name'] == sequence[last].name
    span = group[-1]['epoch'] - group[0]['epoch']
    gaps = [b['epoch']-a['epoch'] for a,b in zip(group,group[1:])]
    assert span >= 600 and min(gaps)>0. and max(gaps)<35, (span,min(gaps),max(gaps))
    assert len({f['hash'] for f in group}) == len(group)
    origin = run['sync']['origin']
    measures = [s for s in run['samples'] if group[0]['epoch'] <= s['epoch'] <= group[-1]['epoch']]
    speeds = [s['kmh'] for s in measures]
    assert len(measures) >= 5 and min(speeds)>80 and max(speeds)>90
    report = dict(game=sha,build=run['build'],browser=run['browser'],query=run['query'],
        source_screen=run['screen'],canvas=run['scene']['canvas'],scene='TRK-16',
        first_index=first,last_index=last,epoch_span_ms=round(span,3),
        largest_gap_ms=round(max(gaps),3),speed_kmh=[min(speeds),max(speeds)],
        recorded_samples=len(measures),distinct_frames=len(group),frames=[])
    out.mkdir()
    for frame in group:
        image = src/frame['name']
        target = out/image.name
        shutil.copyfile(image,target)
        assert sha256(target.read_bytes()).hexdigest()==frame['hash']
        report['frames'].append(dict(frame,elapsed_ms=round(frame['epoch']-group[0]['epoch'],3),
                                    estimated_race_ms=round(frame['epoch']-origin,3)))
    (out/'interval.json').write_text(json.dumps(report,indent=2)+'\n')
    print('Elapsed on compositor',round(span,2),'ms;',len(group),'original frames;',
          'largest gap',round(max(gaps),2),'ms;',min(speeds),max(speeds),'km/h')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for label,kind in [('src',Path),('out',Path),('sha',str),('first',int),('last',int)]:
        parser.add_argument(label,type=kind)
    interval(**vars(parser.parse_args()))
