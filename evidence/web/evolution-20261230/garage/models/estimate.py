"""Read current TougeRun source and estimate 1D acceleration. Run from repo root.
Python double arithmetic. Not a Godot, scene, player, AI lap or device test.
Godot 4.7 Curve convention: https://github.com/godotengine/godot/blob/4.7-stable/scene/resources/curve.cpp#L385-L414
Cache: https://github.com/godotengine/godot/blob/4.7-stable/scene/resources/curve.cpp#L492-L550
Default: https://docs.godotengine.org/en/4.7/classes/class_curve.html#class-curve-property-bake-resolution
"""
from pathlib import Path
import json,math,re,hashlib,sys
output=Path(__file__).resolve().parent
root=Path(sys.argv[1]) if len(sys.argv)>1 else Path.cwd()
files=['game/scripts/physics/car_spec.gd','game/resources/cars/proto_a.tres','game/scripts/physics/car_catalog.gd','game/scripts/physics/car_dynamics.gd','game/resources/guia.json','game/scripts/ai/path_driver.gd','game/scripts/physics/arcade_car.gd','game/scripts/core/track_theme.gd','project.godot']
S,R,C,D,J,A,H,W,P=[(root/f).read_text() for f in files]
sha={f:hashlib.sha256((root/f).read_bytes()).hexdigest() for f in files}
default={k:float(v) for k,v in re.findall(r'@export var (\w+): float = ([-0-9.]+)',S)}
default.update({k:float(v) for k,v in re.findall(r'^(\w+) = ([-0-9.]+)$',R,re.M)})
defs={}
for car_id,name,parameters in re.findall(r'\{"id": "(\w+)", "name": "([^"]+)".*?"spec": (\{[^}]+\})',C,re.S):
    defs[car_id] = dict(default, **json.loads(parameters), name=name)
assert list(defs)==['gt','coupe','muscle','sedan','tofu','hyper','pod','liner']
points=[tuple(map(float,t)) for t in re.findall(r'Vector2\(([-0-9.]+), ([-0-9.]+)\), ([-0-9.]+), ([-0-9.]+), 0, 0',R)]
assert len(points)==4 and 'bake_resolution =' not in R and 'sample_baked(x)' in S
HZ=int(re.search(r'common/physics_ticks_per_second=(\d+)',P).group(1))
G=float(re.search(r'const GRAVITY := ([-0-9.]+)',H).group(1))
assert all(x in D for x in ['spec.engine_accel * input.throttle * spec.accel_multiplier','spec.drag * v * v + spec.rolling_resistance','spec.max_speed * spec.overspeed_cap'])
assert 'float(t["grip"]) * 0.86' in W and 'lerpf(1.0, grip, 0.5)' in C
assert 'var max_speed: float = 43.0' in A and 'f.throttle = 0.35' in A
def raw(x):
    for (x0,y0,_,m0),(x1,y1,m1,_) in zip(points,points[1:]):
        if x <= x1:
            span=x1-x0
            t=(x-x0)/span
            u=1-t
            return u**3*y0+3*u*u*t*(y0+m0*span/3)+3*t*t*u*(y1-m1*span/3)+t**3*y1
    return points[-1][1]
baked=[raw(i/99) for i in range(100)]
def curve(x):
    j=min(1,max(0,x))*99
    i=min(int(j),98)
    return baked[i]+(baked[i+1]-baked[i])*(j-i)
def drive(c,v,th=1,grip=1):
    return c['engine_accel']*th*(.5+.5*grip)*curve(v/c['max_speed'])
def resist(c,v):
    return c['drag']*v*v+c['rolling_resistance']
def accel(c,v,th=1,grip=1,up=0):
    return drive(c,v,th,grip)-resist(c,v)-G*up
def equilibrium(c,**kwargs):
    lo,hi=0,c['max_speed']*c['overspeed_cap']
    for _ in range(64):
        m=(lo+hi)/2
        if accel(c,m,**kwargs)>0:lo=m
        else:hi=m
    return (lo+hi)*1.8
def straight(c):
    cap=c['max_speed']*c['overspeed_cap']
    soft=equilibrium(c)
    targets={100:'100',160:'160',soft*.99:'99pct',180.5:'hud181'}
    result={'name':c['name'],'engine_zero_kmh':3.6*c['max_speed'],'equilibrium_kmh':soft,'hard_cap_kmh':3.6*cap,'base_accel':c['engine_accel'],'brake':c['brake_force'],'lateral':c['max_lateral_accel'],'t_s':{},'s_m':{},'v_at_m':{}}
    v=s=0
    for tick in range(HZ*60):
        vn=min(cap,v+accel(c,v)/HZ)
        sn=s+vn/HZ
        for target,name in targets.items():
            if v<target/3.6<=vn:
                f=(target/3.6-v)/(vn-v)
                result['t_s'][name]=(tick+f)/HZ
                result['s_m'][name]=s+f*(sn-s)
        for dist in (100,200,400,600,750,1000):
            if s<dist<=sn:result['v_at_m'][str(dist)]=3.6*(v+(vn-v)*(dist-s)/(sn-s))
        v,s=vn,sn
    result['v60s']=v*3.6
    v=100/3.6
    s=0
    while v>0:
        v=max(0,v-(resist(c,v)+c['brake_force'])/HZ)
        s+=v/HZ
    result['100_to_0_m']=s
    assert abs(result['v60s']-soft)<1e-6
    return result
gt=defs['gt']
def driver_flat():
    v=0
    last=[]
    for i in range(30*HZ):
        th=1 if v<42 else .35 if v<=44 else 0
        assert v<44
        v+=accel(gt,v,th=th)/HZ
        if i>=25*HZ:last.append(v*3.6)
    return {'min_last_5s':min(last),'max_last_5s':max(last),'mean_last_5s':sum(last)/len(last)}
j=json.loads(J)
p=j['samples']
ds=j['length']/len(p)
straight_idx=[i for i,x in enumerate(p) if abs(x[5])<1e-6]
spans=[]
a=straight_idx[0]
for i,n in zip(straight_idx,straight_idx[1:]+[-10]):
    if n!=i+1:
        if (i-a)*ds>600:spans.append((a,i))
        a=n
def run_guia(a,b,v0):
    up=[(p[t+1][1]-p[t][1])/math.dist(p[t][:3],p[t+1][:3]) for t in range(a,b)]
    v,s=v0/3.6,0
    period=0
    d=(b-a)*ds
    row={'s0':ds*a,'s1':ds*b,'length':d,'slope_pct_minmax_approx':[min(up)*100,max(up)*100],'delta_y':p[b][1]-p[a][1],'entry_kmh':v0,'net_a_slope_absmax':max(map(abs,up))*G}
    while s<d:
        v+=accel(gt,v,up=up[min(int(s/ds),len(up)-1)])/HZ
        seg=min(v/HZ,d-s)
        if 180.5<=v*3.6<181.5:
            row.setdefault('hud181_after_m',s)
            period+=seg/v
        s+=seg
    row.update({'hud181_s':period,'end_kmh':v*3.6})
    return row
def sample(kmh):
    v=kmh/3.6
    return {'kmh':kmh,'drive':drive(gt,v),'resistance':resist(gt,v),'net':accel(gt,v)}
def format_result(x):
    if isinstance(x,dict):return {k: format_result(v) for k,v in x.items()}
    if isinstance(x,(list,tuple)):return list(map(format_result,x))
    return round(x,6) if isinstance(x,float) else x
result={'method':'Read current source. Python double, 100 baked points, linear interpolation, 60Hz straight full throttle, no shift/slip/air/boost/brake/steering. No Godot. Guia section uses sampled y gradients across zero-curvature source intervals, hypothetical entry speeds, full gas to end, no pre-braking. Auto uses default flat policy without corner lookahead.','sha256':sha,'curve_points':points,'hz':HZ,'cars':{k:straight(c) for k,c in defs.items()},'gt_ax':[sample(v) for v in [100,140,160,170,175,180,180.5,equilibrium(gt),181,190.8]],'gt_equilibrium_rain':equilibrium(gt,grip=.86),'gt_grade_equilibria':{str(g):equilibrium(gt,up=g/math.sqrt(10000+g*g)) for g in [-5,-1,0,1,5]},'gt_auto':driver_flat(),'guia_long_straights':[run_guia(a,b,v) for a,b in spans for v in [80,100,120,140]],'gt_only_change_max_speed':{str(k):equilibrium(dict(gt,max_speed=k/3.6)) for k in [190.8,240,260,300,330,350]}}
result=format_result(result)
(output/'estimate.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
for i,r in result['cars'].items():
    print(i,r['engine_zero_kmh'],r['equilibrium_kmh'],r['hard_cap_kmh'],r['t_s'],r['s_m'],r['100_to_0_m'])
for k in ['gt_ax','gt_equilibrium_rain','gt_grade_equilibria','gt_auto','guia_long_straights','gt_only_change_max_speed']:print(k,result[k])
