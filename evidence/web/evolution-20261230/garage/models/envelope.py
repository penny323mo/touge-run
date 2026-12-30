"""Hypothetical tunable simcade envelopes. No gearbox interruptions, tyre ellipse, steering, suspension, traffic, slopes or driver reaction.
Inputs are design probes, not measured or manufacturer specifications. Wheel power per kg, drag implied by desired flat equilibrium.
Benchmark starts at 100 km/h on a flat 746 m stage and must finish at 80 km/h, a common synthetic target, not a claim that any car takes Lisboa at 80.
Data derived independently from estimate.py, which also runs to recheck the legacy reference.
"""
from pathlib import Path
from contextlib import redirect_stdout
import json,io,math
with redirect_stdout(io.StringIO()):
    import estimate as legacy
# id, target equilibrium km/h, max launch acceleration, effective wheel W/kg,
# total service decel (incl. coast/drag) at standstill, 200 km/h, upper bound, in m/s^2.
tuning=[('legacyGT',None,None,None,None,None,None),('street',198,5.2,90,9.0,10.0,11.0),('sportsGT',280,8.65,237,11.5,14.0,16.0),('formulaJunior',300,9.55,300,13.0,16.8,18.64),('formulaOpen',345,12.25,740,15.0,28.0,40.0),('superbike',295,10.6,460,9.4,11.3,12.6),('kart',130,6.0,107,10.5,10.5,10.5)]
def probe(config):
    id,top,a0,wp,b0,b200,bmax=config
    if top:
        terminal=top/3.6
        rr=.15
        k=(wp/terminal-rr)/terminal**2
        def acceleration(v):return min(a0,wp/max(v,.5))-rr-k*v*v
        def braking(v):return min(bmax,b0+(b200-b0)*(v/(200/3.6))**2)
    else:
        terminal=legacy.equilibrium(legacy.gt)/3.6
        def acceleration(v):return legacy.accel(legacy.gt,v)
        def braking(v):return legacy.gt['brake_force']+legacy.resist(legacy.gt,v)
    q={'label':id,'equilibrium_kmh':terminal*3.6,'a_mps2_at_181':acceleration(181/3.6) if terminal*3.6>=180 else None}
    # Integrate brake distance by speed using a conservative small step dv, not a scene test.
    def distance(v1,v2):
        n=400
        dv=(v1-v2)/n
        return sum(u/braking(u)*dv for u in (v2+dv*(i+.5) for i in range(n)))
    q['100_0_m']=distance(100/3.6,0)
    q['200_80_m']=distance(200/3.6,80/3.6) if terminal>200/3.6 else None
    q['0_100_s']=None;q['0_200_s']=None
    v=t=s=0
    dt=1/120
    # Flat acceleration line, timed starts. No shift/coast losses in proposed classes.
    for n in range(120*45):
        vn=v+acceleration(v)*dt
        for target,f in [(100,'0_100_s'),(200,'0_200_s')]:
            if v<target/3.6<=vn:q[f]=t+(target/3.6-v)/(vn-v)*dt
        v=vn;t+=dt
        if v>200/3.6:break
    # Accelerate until the remaining distance equals the integrated full-service brake distance.
    s=t=0
    v=100/3.6
    rollout=[]
    while s<=746:
        remain=746-s
        if remain<=distance(v,80/3.6):break
        rollout.append((s,t,v))
        v+=acceleration(v)*dt;s+=v*dt;t+=dt
    q.update({'peak_kmh_746m':v*3.6,'braking_zone_m_746m':746-s,'last100m_before_braking_gain_kmh':(v-min(rollout,key=lambda r:abs(s-100-r[0]))[2])*3.6,'sec_above_99pct_terminal_before_brake':sum(row[2]>=.99*terminal for row in rollout)*dt})
    if id=='formulaJunior':
        # Extra illustration at historical event guide speeds, accounting for a
        # 40m-ramp curve ending at s=1141m, then a 683m run toward the turn.
        # The indicated braking marker and bend speed need not coincide with
        # precisely measured distance to peak curvature in another data set.
        v=265/3.6
        s=0
        while 683-s>distance(v,90/3.6):
            v+=acceleration(v)*dt
            s+=v*dt
        q['optional_683m_265_to_90']={'peak_kmh':3.6*v,'braking_zone_m':683-s,'required_average_g_for_290_90_in_150m':((290/3.6)**2-(90/3.6)**2)/(2*150*9.81)}
    return q
result=legacy.format_result({'limitations':__doc__,'tuning_columns':['id','target_kmh','tractive_start_mps2','wheel_Wkg','total_brake_0','total_brake_200','total_brake_cap'],'tuning':tuning,'probes':[probe(c) for c in tuning]})
Path(__file__).with_suffix('.json').write_text(json.dumps(result,indent=2)+'\n')
for row in result['probes']:print(row)
