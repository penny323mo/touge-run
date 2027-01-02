"""Match compositor PNGs from pass.cjs by wall time. Usage:
python3 -B motion.py <root with rain-a rain-b day-a day-b> <archive> <old SHA> <new SHA>
No rescale, enhancement, blending, generated frames or clock overrides.
"""
from pathlib import Path
import hashlib, json, statistics, struct, subprocess, sys, bisect

def pick(src, sha, lighting, course='16', start=400):
    assert course in ('15','16')
    run=json.loads((src/'run.json').read_bytes())
    assert run['scene']==dict(game=sha,track='TRK-'+course,car='gt',reverse=False,light=lighting,canvas=[1688,780])
    assert run['game']==sha and run['screen']==dict(width=844,height=390)
    assert run['packs']==[['course_trk'+course+'.pck',200]] and run['errors']==[]
    assert run['query'].endswith('auto=1&ghost=0&s='+str(start))
    samples=run['samples']
    assert all(not s['valid'] and s['hits']==0 and s['quality']['msaa']==2 and
               s['quality']['render_scale']==1 and s['quality']['fx'] for s in samples)
    # Telemetry snapshots are held between game updates. Bracket the transitions.
    mid=[.5*(x['epoch']+y['epoch'])-y['t'] for x,y in zip(samples,samples[1:]) if y['t']>x['t']]
    origin=statistics.median(mid)
    worst=max(abs(x-origin) for x in mid)
    assert len(mid)>=20 and worst<65,(src.name,len(mid),worst)
    frames=sorted(run['frames'],key=lambda v:v['epoch'])
    assert len({f['name'] for f in frames})==len(frames)
    for f in frames:
        assert Path(f['name']).name==f['name']
        im=(src/f['name']).read_bytes()
        assert hashlib.sha256(im).hexdigest()==f['hash']
        assert im[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('!II',im[16:24])==(844,390)
    stamps=[f['epoch']-origin for f in frames]
    assert stamps[0]<2200 and stamps[-1]>8235
    def near(ms):
        j=bisect.bisect_left(stamps,ms)
        return min((j-1,j),key=lambda k:abs(stamps[k]-ms))
    selected=[near(2250+i*1000/60) for i in range(360)]
    largest=max(abs(2250+i*1000/60-stamps[k]) for i,k in enumerate(selected))
    count=len(set(selected))
    print(src.name,len(frames),count,'bounds ms',round(worst,1),round(largest,1))
    # Recording continuity, never a performance measurement.
    assert largest<47 and count>=270,(src.name,largest,count)
    run['sync']=dict(origin=origin,telemetry_spread_ms=worst,nearest_frame_ms=largest,
                     output_first_ms=2250,output_hz=60,source_index=selected,
                     order='timestamp',distinct=count)
    return run, [src/frames[k]['name'] for k in selected]

def main(src,archive,old,new):
    series={}
    for lighting in ('rain','day'):
        for k,sha in (('a',old),('b',new)):
            name=lighting+'-'+k
            series[name]=pick(src/name,sha,'night' if lighting=='rain' else 'day')
        left,right=(series[lighting+'-'+x][0] for x in ('a','b'))
        assert left['browser']==right['browser'] and left['query']==right['query']
    archive.mkdir()
    for name,(run,files) in series.items():
        (archive/(name+'.json')).write_text(json.dumps(run,indent=2)+'\n')
        for j in [98, 155, 183, 201, 221, 261, 285, 309]:
            (archive/(name+'-%03d.png'%j)).write_bytes(files[j].read_bytes())
    out=archive/'Promenade.mp4'
    proc=subprocess.Popen(['ffmpeg','-nostdin','-v','error','-n','-f','image2pipe','-threads','2','-framerate','60',
         '-c:v','png','-i','-','-an','-c:v','libx264','-threads','3','-crf','13','-preset','medium','-pix_fmt','yuv420p',
         '-movflags','+faststart',str(out)],stdin=subprocess.PIPE)
    with proc.stdin:
        for name in ('day-b','rain-b'):
            for file in series[name][1]:
                proc.stdin.write(file.read_bytes())
    assert proc.wait()==0
    probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries',
        'stream=width,height,r_frame_rate,duration,codec_name,nb_frames','-of','json',str(out)]))
    video,=probe['streams']
    assert (video['width'],video['height'],video['codec_name'],video['r_frame_rate'],
            int(video['nb_frames']),float(video['duration']))==(844,390,'h264','60/1',720,12.)
    subprocess.run(['ffmpeg','-v','error','-xerror','-threads','2','-i',str(out),'-f','null','-'],check=True)
    probe.update(sha256=hashlib.sha256(out.read_bytes()).hexdigest(),clips=['day-b','rain-b'])
    (archive/'film.json').write_text(json.dumps(probe,indent=2)+'\n')
    print(video,out.stat().st_size)

if __name__=='__main__':
    main(Path(sys.argv[1]),Path(sys.argv[2]),*sys.argv[3:])
