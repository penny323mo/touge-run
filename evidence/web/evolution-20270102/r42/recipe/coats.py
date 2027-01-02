"""Pair an earlier weather pass with the final web capture.
Both inputs are unaltered pass.cjs folders. Align each by recorded game
telemetry exactly as for Promenade.mp4. Top is previous, bottom is current.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
from hashlib import sha256
import json
import subprocess as sp
import sys
from motion import pick


def build(first,second,output,old,new):
    a,frames=pick(first,old,'night')
    b,new_frames=pick(second,new,'night')
    assert a['browser']==b['browser'] and a['query']==b['query']
    assert a['build']!=b['build'] and len(frames)==len(new_frames)==360
    assert b==json.loads((output/'rain-b.json').read_bytes())
    (output/'previous.json').write_text(json.dumps(a,indent=2)+'\n')
    # Share original files via symlinks. No interpolation or colour grading.
    film=output/'Coats.mp4'
    with TemporaryDirectory(prefix='quay-frames-') as d:
        folder=Path(d)
        for label,seq in [('a',frames),('b',new_frames)]:
            for i,path in enumerate(seq):
                (folder/f'{label}{i:03}.png').symlink_to(path.resolve(strict=True))
        sp.run(['ffmpeg','-nostdin','-v','error','-n',
                '-framerate','60','-threads','1','-i',str(folder/'a%03d.png'),
                '-framerate','60','-threads','1','-i',str(folder/'b%03d.png'),
                '-filter_complex','[0:v][1:v]vstack=inputs=2[v]','-map','[v]',
                '-an','-c:v','libx264','-threads','3','-preset','medium','-crf','13',
                '-pix_fmt','yuv420p','-movflags','+faststart',str(film)],check=True)
    info=json.loads(sp.check_output(['ffprobe','-v','error','-show_entries',
        'stream=width,height,r_frame_rate,duration,codec_name,nb_frames','-of','json',str(film)]))
    stream,=info['streams']
    assert (stream['width'],stream['height'],stream['codec_name'],stream['r_frame_rate'],
        int(stream['nb_frames']),float(stream['duration']))==(844,780,'h264','60/1',360,6.)
    sp.run(['ffmpeg','-v','error','-nostdin','-xerror','-threads','2','-i',str(film),'-f','null','-'],check=True)
    info.update(sha256=sha256(film.read_bytes()).hexdigest(),top=old,bottom=new)
    info['aligned']=[]
    for j in [*range(162, 235, 6), *range(237, 343, 3)]:
        pair=[]
        for label,run,seq in [('previous',a,frames),('candidate',b,new_frames)]:
            original=seq[j]
            stamp=next(f['epoch'] for f in run['frames'] if f['name']==original.name)
            near=min(run['samples'], key=lambda s:abs(s['epoch']-stamp))
            if j % 12 == 0 or j in (258, 270, 282, 294, 306, 318, 330):
                (output/f'{label}-{j:03d}.png').write_bytes(original.read_bytes())
            pair.append(dict(side=label,source=original.name,sha256=sha256(original.read_bytes()).hexdigest(),
                race_ms=round(stamp-run['sync']['origin'],2), nearest_telemetry_ms=near['t'],
                kmh=near['kmh'],telemetry_distance_ms=round(abs(near['epoch']-stamp),2)))
        info['aligned'].append(dict(index=j,video_s=round(j/60,3),frames=pair))
    (output/'coats.json').write_text(json.dumps(info,indent=2)+'\n')
    print(stream,film.stat().st_size)


if __name__=='__main__':
    build(Path(sys.argv[1]),Path(sys.argv[2]),Path(sys.argv[3]),sys.argv[4],sys.argv[5])
