"""Project measured pale paver samples into the saved square dropoff camera.
Usage: V=/.../r24 python3 portico_probe.py look-final
Only reads the supplied Godot images and their capture manifests. Y-prime is a
display-code comparison (0..255), not linear radiance. The ground samples assume
the deployed portico layout and the camera's horizontal bearing along -X.
"""
import hashlib,math,os,subprocess,json,statistics,itertools,sys
from pathlib import Path
D=Path(os.getenv('V'))/(sys.argv[1] if len(sys.argv)>1 else 'look-final')
def read(name):
 p=D/(name+'.png');meta=json.loads(p.with_suffix('.json').read_text())
 assert hashlib.sha256(p.read_bytes()).hexdigest()==meta['sha256']
 m=meta['width'];n=meta['height']
 if not (m==n==1280): raise ValueError([m,n])
 eye=meta['eye'];target=meta['target']
 assert abs(eye[2]-target[2])<1e-4 and eye[0]>target[0]
 f=m*.5/math.tan(math.radians(meta['fov']*.5))
 rotation=math.atan2(target[1]-eye[1],eye[0]-target[0])
 c,s=math.cos(rotation), math.sin(rotation)
 rgb=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-threads','1','-filter_threads','1','-i',str(p),'-frames:v','1','-pix_fmt','rgb24','-f','rawvideo','-'])
 assert len(rgb)==m*n*3
 def sample(x,y,z):
  a,b,d=x-eye[0],y-eye[1],z-eye[2]
  depth=-a*c+b*s
  u,v=round(m/2-f*d/depth),round(n/2-f*(a*s+b*c)/depth)
  if not 0<=u<m or not 0<=v<n:raise ValueError([x,y,z,u,v])
  off=(v*m+u)*3
  r,g,b=rgb[off:off+3]
  return u,v, .2126*r+.7152*g+.0722*b
 return sample
fs=[read(h+'-dropoff') for h in ['day','night']]
print('x,z,screen_x,screen_y,day_median_Yprime,night_median_Yprime,location')
def tile(x,z,size,label):
 parts=[]
 for sample in fs:
  u,v,val=sample(x,3.967583,z)
  cells=[sample(x+dx*size/12,3.967583,z+dz*size/12)[2] for dx,dz in itertools.product(range(-6,7),repeat=2)]
  parts.append(round(statistics.median(cells),1))
 print(f'{x:.3f},{z:.3f},{u},{v},{parts[0]},{parts[1]},{label}')

for dx in [.08,.21,.42,.76,1.22,1.64,2.06]:
 tile(-17.94+dx,-314.83,.135,'east of centre pier plinth %.2f m'%dx)
for z in [-319.37,-318.68,-317.8]:
 for dx in [-3.55,-2.9,-2.,-.72,.72,2.,2.9,3.55]:
  tile(-23.72+dx,z,.28,'clear of red stripes; x offset %.2fm'%dx)
