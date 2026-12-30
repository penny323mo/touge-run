"""Geometry check only. No runtime, steering, tyre, yaw-transient or collision simulation.
For the bend between the two long straights, link straight lines offset toward
the outside of the turn by a circular fillet or a raised-cosine curvature ramp.
Sample the arc and 60m tangent
extensions at <= 0.5m. Compare an illustrative 5.0 x 2.0 m rectangular footprint
to sampled track half-width by projection to nearby centreline segments. The geometric path does not demonstrate actual driveability.
"""
from pathlib import Path
import math,json,sys
root=Path(sys.argv[1]) if len(sys.argv)>1 else Path.cwd()
data=json.loads((root/'game/resources/guia.json').read_text())
p=data['samples']
ds=data['length']/len(p)
def pos(i):return complex(p[i][0],p[i][2])
def right(h):return complex(math.cos(h),-math.sin(h))
def fwd(h):return -1j*right(h)
def dot(a,b):return (a*b.conjugate()).real
def cross(a,b):return (a.conjugate()*b).imag
def peak(a,b):
    i=max(range(round(a/ds),round(b/ds)),key=lambda t:abs(p[t][5]))
    k=abs(p[i][5])
    return {'range_approx_m':[a,b],'s_abs_k_peak':i*ds,'abs_k_peak':k,'min_R':1/k,'GT_const13mps2_kmh':3.6*math.sqrt(13/k),'const2.6g_kmh':3.6*math.sqrt(2.6*9.81/k)}
def lateral_clearance(z,near):
    best=(math.inf,0,0)
    for i in range(near-8,near+9):
        a,b=pos(i),pos(i+1)
        t=min(1,max(0,dot(z-a,b-a)/abs(b-a)**2))
        d=z-(a+(b-a)*t)
        signed=dot(d,1j*(b-a)/abs(b-a))
        w=p[i][3]+(p[i+1][3]-p[i][3])*t
        if abs(d)<best[0]:best=(abs(d),signed,w)
    return best[2]-best[0],best[1]
def fillet(radius,outside,ramp=0):
    a,b=round(890/ds),round(1210/ds)
    h0,h1=p[a][4],p[b][4]
    n0,n1=right(h0),right(h1)
    t0,t1=fwd(h0),fwd(h1)
    # Symmetric entry, constant-radius, exit. Each ramp contributes half
    # its length toward total turning angle at peak curvature 1/radius.
    length=(h0-h1)*radius+ramp
    assert length>=2*ramp
    N=math.ceil(length*2)
    def angle(s):
        if ramp and s<ramp:
            return h0-(s-ramp/math.pi*math.sin(math.pi*s/ramp))/(2*radius)
        if ramp and s>length-ramp:
            r=length-s
            return h1+(r-ramp/math.pi*math.sin(math.pi*r/ramp))/(2*radius)
        return h0-(s-.5*ramp)/radius
    offsets=[0j]
    for j in range(N):
        offsets.append(offsets[-1]+length/N*fwd(angle(length*(j+.5)/N)))
    # Match the terminal pose to the offset exit tangent.
    c0=pos(a)-outside*n0
    c1=pos(b)-outside*n1
    start=c0+t0*cross(c1-c0-offsets[-1],t1)/cross(t0,t1)
    end=start+offsets[-1]
    assert abs(dot(end-c1,n1))<1e-6
    s_in=a*ds+dot(start-pos(a),t0)
    s_out=b*ds+dot(end-pos(b),t1)
    poses=[]
    for i in range(-120,0):poses.append((start+i*.5*t0,h0,s_in+i*.5))
    for i in range(N+1):
        poses.append((start+offsets[i],angle(i*length/N),s_in+(s_out-s_in)*i/N))
    for i in range(1,121):poses.append((end+i*.5*t1,h1,s_out+i*.5))
    lows=[];offsets=[]
    for z,h,near_m in poses:
        i=round(near_m/ds)
        offsets.append(lateral_clearance(z,i)[1])
        for x in [-1,1]:
            for y in [-2.5,2.5]:
                lows.append(lateral_clearance(z+right(h)*x+fwd(h)*y,i)[0])
    return {'radius_m':radius,'ramp_in_out_m_each':ramp,'ramp_seconds_each_at_265':ramp/(265/3.6),'path_length_excluding_extensions_m':length,'nominal_outside_m':outside,'heading_change_deg':math.degrees(h1-h0),'arc_start_end_projected_s':[s_in,s_out],'min_max_track_offset_m':[min(offsets),max(offsets)],'min_corner_to_nominal_rail_m':min(lows),'poses_sampled':len(poses),'g_at_265':(265/3.6)**2/radius/9.81}
def rd(x):
    if isinstance(x,dict):return {k:rd(v) for k,v in x.items()}
    if isinstance(x,(list,tuple)):return list(map(rd,x))
    return round(x,6) if isinstance(x,float) else x
report=rd({'assumptions':__doc__, 'peaks':[peak(180,290),peak(1000,1100),peak(1800,1915),peak(4500,4630)],'bend_centerline_g_at_265':(265/3.6)**2*peak(1000,1100)['abs_k_peak']/9.81,'possible_lines':[fillet(r,d) for r,d in [(215,2.8),(230,3.1),(250,3.5),(270,3.9)]]+[fillet(250,3.5,ramp) for ramp in [30,40,60,80]]})
print(json.dumps(report,indent=1))
Path(__file__).with_suffix('.json').write_text(json.dumps(report,indent=2)+'\n')
