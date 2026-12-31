"""Angular and screen-plane cross-check of way 422413328. Requires only NumPy.
All angles clockwise from true north. Pixel origin upper left. Distances in m.
Run without the photographs. The control points are manual observations.
"""
import json, math
import numpy as np
from pathlib import Path
P=Path(__file__).resolve().parent
R=np.array([[-748.02,-216.53],[-742.86,-216.65],[-742.48,-202.45],[-747.64,-202.33]])
C=R.mean(axis=0)
rot=np.array([[.9267075486066869,.3757833409763995],[.3757833409763995,-.9267075486066869]])
axis=R[2]-R[1]
L=float(np.linalg.norm(axis))
B=float(np.linalg.norm(R[1]-R[0]))
normal=np.array([axis[1],-axis[0]])/L
def bearing(v):
 e,n=rot@v
 return math.degrees(math.atan2(e,n))%360
F=1200*24/math.hypot(36,24)
# XZ from the geotag. EXIF heading. Estimated visible outer limits, upper tip and possible local horizon.
obs={'03':([-700.14,-270.35],221.58,[29,211],95,[449,489]),'17':([-546.11,-271.22],249.71,[255,342],321,[432,458])}
def view(pos,yaw,sil,top,horizons):
 d=float(np.linalg.norm(C-pos))
 b=bearing(C-pos)
 da=math.radians(b-yaw)
 x=480+F*math.tan(da)
 cols=[480+F*math.tan(math.radians(bearing(v-pos)-yaw))for v in R]
 vis_c=sum(sil)*.5
 err=b-(yaw+math.degrees(math.atan((vis_c-480)/F)))
 def h(yh):
  p=(yh-360)/F
  u=(top-360)/F
  return 1.6+d*math.cos(da)*(p-u)/(1+p*u)
 return dict(xz=pos,heading=yaw,range_m=d,bearing=b,heading_delta=b-yaw,project_x=x,base_extent=[min(cols),max(cols)],visible_extent=sil,ratio=(sil[1]-sil[0])/(max(cols)-min(cols)),centre_error_deg=err,tip_y=top,assumed_horizon_y=horizons,height_sensitivity_m=list(map(h,horizons)))
# TL TR BR BL of the display aperture. Highest visible tip and low endpoint near the same side.
controls={'lake_768x768':[[[358,272],[454,307],[457,440],[360,423]],[359,46],[368,582]],
          'upper_550x976':[[[293,517],[440,468],[420,640],[272,707]],[338,159],[217,893]]}
def rectify(corners,tip,foot):
 m=[];v=[]
 for (x,y),(u,w) in zip(corners,[(0,0),(1,0),(1,1),(0,1)]):
  m.extend([[x,y,1,0,0,0,-x*u,-y*u],[0,0,0,x,y,1,-x*w,-y*w]])
  v.extend([u,w])
 T=np.append(np.linalg.solve(m,v),1).reshape(3,3)
 def ordinate(pt):
  p=T@np.array([*pt,1])
  return p[1]/p[2]
 a=ordinate(tip)
 b=ordinate(foot)
 return [b-a, (b-a)*37*.3048,(b-1)*37*.3048]
def screen(sample):
 # Worst min/max from changing one coordinate at a time. Not a confidence interval.
 corners,tip,foot=sample
 xy=np.array(corners+[tip,foot])
 variants=[]
 for i in range(12):
  for sign in [-1,1]:
   v=xy.copy()
   v.flat[i]+=sign*(3 if i<8 else 8)
   variants.append(rectify(v[:4],v[4],v[5])[1])
 ratio,height,sill=rectify(corners,tip,foot)
 return dict(screen_corners=corners,tip=tip,foot=foot,multiple=ratio,height_m=height,screen_bottom_m=sill,one_component_sensitivity=[min(variants),max(variants)])
out=dict(way=422413328,ring=R.tolist(),centre=C.tolist(),length=L,width=B,normal_xz=normal.tolist(),faces=[bearing(normal),bearing(-normal)],photo_focal_px=F,geotag_views={key:view(*a) for key,a in obs.items()},display_rectification={key:screen(a) for key,a in controls.items()})
def tidy(v):
 if isinstance(v,dict):return {k:tidy(x)for k,x in v.items()}
 if isinstance(v,list):return [tidy(x)for x in v]
 if isinstance(v,(float,np.floating)):return round(float(v),5)
 return v
text=json.dumps(tidy(out),ensure_ascii=False,indent=2)
(P/'marquee.json').write_text(text+'\n')
print(text)
