"""Quantify same-pixel line transitions. ROI values are diagnostics, not a rating."""
from pathlib import Path
import json
import subprocess
import numpy as np

data = Path(__file__).resolve().parents[1]
pairs = [("i",2),("i4",4),("edges",4)]
rois = dict(windows=(1059,73,621,384), leaves=(1920,145,420,252), sloping_mast=(370,253,161,286),rail=(1832,686,675,260))
results={}
station=[]
for directory,samples in pairs:
    source=data/directory/'resFirst'
    record=json.loads(source.with_suffix('.json').read_text())
    a=record['a']
    assert a['canvas']==[2532,1170] and a['q']['render_scale']==1 and record['errors']==[]
    assert all(x['actual']==x['request']==samples for x in a['gl']['samples'] if x['w']==2532)
    station.append([record['query'],record['engine'],a['pos'],a['speed']])
    rgb=subprocess.check_output(['ffmpeg','-nostdin','-threads','1','-v','error','-i',source.with_suffix('.png'),'-pix_fmt','rgb24','-f','rawvideo','pipe:1'])
    frame=np.frombuffer(rgb,dtype=np.uint8).reshape(1170,2532,3)
    result=results[directory]={'built':a['build'],'samples':samples}
    for name,(x,y,w,h) in rois.items():
        patch=frame[y:y+h,x:x+w].astype('float32')
        light=patch[:,:,0]*.2126+patch[:,:,1]*.7152+patch[:,:,2]*.0722
        dx,dy=np.diff(light,axis=1),np.diff(light,axis=0)
        result[name]={'pixels':int(light.size),'adjacent_jumps_over_60':int((abs(dx)>60).sum()+(abs(dy)>60).sum()),
                      'rms_neighbour_delta':round(float(np.sqrt((np.square(dx).mean()+np.square(dy).mean())*.5)),3),
                      'mean_srgb_luma':round(float(light.mean()),2)}
assert station[1:]==[station[0]]*2
print(json.dumps({'camera':station[0],'xywh':rois,'data':results},indent=2))
