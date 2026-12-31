"""Original C1 race roadway. The stacked highways are a separate survey layer.

A continuous indexed strip per physical edge avoids sliced corners and keeps
the real contact face at the measured half-width. UV.x is forward chainage,
except in the bores where it restarts exactly at the light-run origin.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import numpy as np

from survey import Survey, spans

# Material numbers shared with c1_infrastructure.gdshader.
WALL, CAP, FASCIA, SCREEN, SOFFIT, CUT, TILE, CROWN, LAMP, LOUVRE, LINTEL, EXIT, DUCT = range(13)
UP = np.array([0., 1., 0.])


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1.e-9)


def groups(mask):
    k = np.flatnonzero(mask)
    if not len(k):
        return
    for run in np.split(k, np.flatnonzero(np.diff(k) > 1) + 1):
        yield np.r_[run, run[-1]+1]


class Sections:
    def __init__(self):
        self.arrays = []
        self.n = 0

    def strip(self, a, b, along, bottom, top, normal, rgb, kind):
        """Share each pair of vertices between the preceding and next facet."""
        m = len(a)
        p = np.stack((a, b), axis=1).reshape(-1, 3)
        d = .5 * (np.diff(a, axis=0)+np.diff(b, axis=0))
        across = b-a
        raw = np.cross(d, .5*(across[1:]+across[:-1]))
        targets = np.broadcast_to(np.array(normal), a.shape)
        dots = (raw * (targets[1:]+targets[:-1])).sum(axis=1)
        assert np.all(dots>0) or np.all(dots<0), (kind, float(along[0]), dots.min(), dots.max())
        faces = np.arange(m-1, dtype=np.int32)[:, None, None]*2 + np.array(
            [[0, 1, 2], [1, 3, 2]], np.int32)
        if dots[0] < 0:
            faces = faces[:,:,::-1]
            raw = -raw
        normals = unit(np.vstack((raw[0], raw[:-1]+raw[1:], raw[-1])))
        n = np.repeat(normals, 2, axis=0)
        v = np.column_stack((np.broadcast_to(bottom, (m,)), np.broadcast_to(top, (m,))))
        uv = np.c_[np.repeat(along, 2), v.ravel()]
        c = np.empty((2*m, 4), dtype='f')
        c[:, :3] = rgb
        c[:, 3] = kind
        self.arrays.append((p, n, uv, c, faces.reshape(-1,3)+self.n))
        self.n += len(p)

    def write(self, file):
        p, n, uv, c, i = [np.concatenate(q).astype('i' if k==4 else 'f') for k,q in enumerate(zip(*self.arrays))]
        assert np.isfinite(p).all() and np.isfinite(uv).all()
        assert np.all(np.abs(np.linalg.norm(n,axis=1)-1)<.0001)
        a,b,d = p[i].transpose(1,0,2)
        cross = np.cross(b-a,d-a)
        dot = np.sum(cross*n[i[:,0]],axis=1)
        assert dot.max()<-.000001, (file,dot.max())
        np.savez(file, p=p, n=n, uv=uv, c=c, i=i)
        return dict(vertices=len(p),faces=len(i),materials=np.bincount(c[:,3].astype(int)).tolist())


# Event noise abatement along the residential side, with open sight lines
# to the tower over Shiba Park, the moat, Marunouchi and the river.
PANELS = {
    -1: [(0, 320), (490, 1040), (1230, 1432), (1452, 1980), (2720, 2884),
         (3060, 3430), (3540, 3610), (6835, 6980), (7132, 7370), (7610, 7750),
         (8065, 8190), (9484, 9710), (12580, 12850), (13208, 13573), (13770, 13847)],
    1: [(190, 515), (1030, 1296), (1560, 1890), (1960, 2070), (2784, 3032),
        (3356, 3604), (7240, 7460), (9600, 9720),
        (12680, 13162), (13470, 13642)]
}


def river_rail(t, mesh):
    """Over the river the median opens onto the other deck and the quays.

    Keep the continuous crash wall below. Add real gaps between the folded
    steel rails so the sight line does not depend on alpha sorting or fog.
    """
    zinc = (.72,.737,.699)
    green = (.45,.56,.54)
    for start, end in ((8554.,8700.), (8956.,9078.)):
        k = np.flatnonzero((t.s>=start) & (t.s<=end) & (t.kind=='deck'))
        assert len(k)>54 and np.all(np.diff(k)==1)
        along = t.s[k]
        normal = t.r[k]
        foot = t.p[k]+normal*(t.w[k,None]+.16)
        # Two raised metal rails on the approach to the bank. A short
        # run of screened rail marks the former Gofukubashi junction.
        for y in ((1.10,1.41) if start<8800. else (1.13,)):
            lower = foot+UP*y
            upper = lower+UP*.128
            mesh.strip(lower,upper,along,y,y+.128,-normal,zinc,CAP)
            mesh.strip(upper,upper+normal*.176,along,y+.128,y+.128,UP,(.76,.77,.735),CAP)
            back = normal*.176
            mesh.strip(lower,lower+back,along,y,y,-UP,(.48,.5,.48),CAP)
            mesh.strip(lower+back,upper+back,along,y,y+.128,normal,zinc,CAP)
        length = int(np.searchsorted(along, 8990.)) if start>8900. else 0
        for i,j in enumerate(k):
            screened = i<=length and length>0
            if not screened and i%2==1 and i!=len(k)-1:
                continue
            pos = foot[i]+normal[i]*.102
            delta = t.f[j]*.065
            h = 2.31 if screened else (1.442 if start<8800. else 1.173)
            s = np.array([along[i]-.065,along[i]+.065])
            strip = np.array([pos-delta,pos+delta])
            colour = green if screened else zinc
            mesh.strip(strip+UP*.917,strip+UP*h,s,.917,h,-normal[i],colour,CAP)
            # At driver height the return on each post is more visible
            # than its inner face. Both ends meet the folded steel section.
            for side in (-1,1):
                inner = pos+side*delta
                across = np.array([inner,inner+normal[i]*.092])
                u = np.full(2,along[i]+side*.065)
                mesh.strip(across+UP*.916,across+UP*h,u,.916,h,t.f[j]*side,colour,CAP)
        if not length:
            continue
        end_post = length+1
        lintel = foot[:end_post]+normal[:end_post]*.078+UP*2.28
        mesh.strip(lintel,lintel+UP*.082,along[:end_post],2.28,2.362,-normal[:end_post],green,CAP)
        brim = lintel+UP*.082
        mesh.strip(brim,brim+normal[:end_post]*.124,along[:end_post],
                   2.362,2.362,UP,(.68,.749,.693),CAP)
        # The photographs include temporary diagonal work-site braces.
        # Only the open wire screen is part of this closed-course layout.
        for h in (1.44,1.63,1.82,2.01,2.20):
            cable = foot[:end_post]+normal[:end_post]*.095+UP*h
            mesh.strip(cable,cable+UP*.035,along[:end_post],h,h+.035,-normal[:end_post],green,CAP)


def deck(t):
    mesh = Sections()
    mid = .5*(t.s[1:]+t.s[:-1])
    # Do not add another vehicle deck at each crossing. This is only
    # the slab under the driven lane and its continuous concrete edges.
    elevated = (t.kind[:-1]=='deck')
    for k in groups(elevated):
        bottom = t.p[k]-UP
        reach = t.r[k]*(t.w[k, None]+.41)
        mesh.strip(bottom-reach, bottom+reach, t.s[k], -t.w[k], t.w[k],
                   -UP, (.275,.318,.317), SOFFIT)
    for side in (-1,1):
        outer = side*t.r
        edge = t.p+outer*t.w[:,None]
        mesh.strip(edge-.055*UP, edge+.92*UP, t.s, -.055, .92, -outer, (.685,.67,.626), WALL)
        mesh.strip(edge+.92*UP, edge+.92*UP+outer*.41, t.s, 0., .41, UP, (.78,.765,.70), CAP)
        for k in groups(elevated):
            lip = edge[k]+outer[k]*.41
            mesh.strip(lip-UP, lip+.92*UP, t.s[k], -1., .92, outer[k], (.547,.591,.588), FASCIA)
        mask = np.zeros_like(mid, bool)
        for a,b in PANELS[side]:
            mask |= (mid>=a) & (mid<b)
        for k in groups(mask & elevated):
            toe = edge[k]+outer[k]*.372
            mesh.strip(toe+.91*UP, toe+3.45*UP, t.s[k], .91, 3.45, -outer[k], (.567,.621,.63), SCREEN)
            mesh.strip(toe+3.45*UP, toe+3.45*UP-outer[k]*.094, t.s[k], 0., .094, UP,
                       (.57,.605,.64), CAP)
    river_rail(t,mesh)
    return mesh


def wall_height(t):
    """Follow the street above the cutting, not cars on the expressway.

    On the Kyo-bashi / Ginza trench the centre of the DEM alternates
    between the carriageway (-3 m) and the bridges (+4 m). Sample beyond
    both carriageways. A robust street profile keeps crossing abutments
    level without pulling the side parapets up each overpass.
    """
    from scipy.interpolate import RegularGridInterpolator
    from scipy.ndimage import gaussian_filter1d, median_filter
    dem_path = Path(__file__).resolve().parents[1]/'structures/data/dem.npz'
    with np.load(dem_path) as d:
        terrain = RegularGridInterpolator((d['x'], d['z']), np.cumsum(d['delta_cm'],axis=1)*.01)
    section = np.clip(t.ground-t.y+.75, 2.65, 9.95)
    h = gaussian_filter1d(section,3.8,truncate=2.65,mode='nearest')
    k = np.flatnonzero((t.s>=9780.) & (t.s<12430.))
    margin = np.array([-29.,-23.,-17.,-14.,26.,29.,32.,36.])
    xy = t.p[k,None,::2]+t.r[k,None,::2]*margin[None,:,None]
    level = np.median(terrain(xy),axis=1)
    coping = gaussian_filter1d(median_filter(level,19,mode='nearest'),10.,mode='nearest')
    h[k] = np.clip(coping+.81-t.y[k],2.20,9.95)
    for a,b in t.tunnels:
        for end in (a,b):
            h = np.maximum(h,6.51-np.abs(t.s-end)*.10)
    return h


def cutting(t,mesh,h):
    for k in groups(t.kind[:-1]=='cutting'):
        # At Uneme the opposite roadway passes through the second arch.
        # Its retaining wall stands behind the inbound lanes. The low
        # concrete divider still follows the original collision boundary.
        uneme = 11400 < t.s[k[0]] < 11405
        for side in (-1,1):
            outer = t.r[k]*side
            offset = 12.33 if uneme and side==1 else .37
            toe = t.p[k]+outer*(t.w[k,None]+offset)
            rim = toe+UP*h[k,None]
            low = -.82 if offset>1. else .58
            mesh.strip(toe+low*UP,rim,t.s[k],low,h[k],-outer,(.573,.594,.543),CUT)
            mesh.strip(rim-outer*.18,rim+outer*.49,t.s[k],0.,.67,UP,(.63,.62,.56),CAP)
            mesh.strip(rim-outer*.18-.24*UP,rim-outer*.18,t.s[k],0.,.24,-outer,(.48,.49,.445),CAP)
            if offset>1.:
                # Seal the 2.5 m maintenance strip between the concrete
                # divider and the counterflow. No pavement on the race side.
                edge = t.p[k]+outer*(t.w[k,None]+.385)-UP*.05
                mesh.strip(edge,edge+outer*3.13,t.s[k],-.3,.0,UP,(.205,.222,.218),SOFFIT)


def bores(t):
    mesh = Sections()
    h = wall_height(t)
    cutting(t,mesh,h)
    for tunnel,(a,b) in enumerate(t.tunnels):
        # Use actual 2 m sections for contact with the wall and roof. Insert
        # the half-interval end stations so rain coverage meets each portal.
        chain = np.r_[a, t.s[(t.s>a)&(t.s<b)], b]
        p = np.column_stack([np.interp(chain,t.s,v) for v in t.p.T])
        w = np.interp(chain,t.s,t.w)
        r = unit(np.column_stack([np.interp(chain,t.s,v) for v in t.r.T]))
        s = chain-a
        ceiling = 5.83 if tunnel in (0,2,3) else 5.65
        reach = r*(w[:,None]+.37)
        top = p+UP*ceiling
        mesh.strip(top-reach,top+reach,s,-w-.37,w+.37,-UP,(.238,.255,.26),CROWN)
        for side in (-1,1):
            normal = r*side
            toe = p+reach*side
            mesh.strip(toe+.74*UP,toe+UP*ceiling,s,.74,ceiling,-normal,
                       [(.82,.812,.767), (.61,.679,.646), (.732,.661,.535),
                        (.594,.668,.706), (.78,.782,.755), (.757,.732,.596)][tunnel], TILE)
            # A recessed service trunk follows the wall, including bends.
            # Keep it behind the coping face and continue around the cut-outs.
            shelf = (1.24,1.53,1.35,1.29,1.44,1.21)[tunnel]
            rim = toe+UP*shelf
            inset = normal*.17
            mesh.strip(rim-inset-UP*.207,rim-inset,s,0.,.207,-normal,(.255,.3,.328),DUCT)
            mesh.strip(rim-inset,rim,s,.207,.383,UP,(.524,.52,.471),DUCT)
            # The chamfer and the continuous light carrier sit outside the
            # car envelope. Illumination phase follows TrackBuilder.tunnel_metres.
            upper = toe+UP*ceiling
            mesh.strip(upper-UP*.64,upper-normal*.72,s,0.,.96,-normal-UP,(.34,.363,.371),LOUVRE)
            # Sloped lower reflector on a dark cable tray. The lower
            # lip stays outside the wall contact plane at every station.
            lower = upper-UP*.99-normal*.044
            back = upper-UP*.751-normal*.28
            mesh.strip(lower,back,s,0.,.335,-normal-UP,(.84,.90,.94),LAMP)
            mesh.strip(back,upper-UP*.63-normal*.041,
                       s,0.,.27,-normal+UP,(.264,.29,.318),LOUVRE)
            mesh.strip(upper-UP*1.06-normal*.044,lower,
                       s,0.,.07,-normal,(.205,.225,.268),LOUVRE)
            if side==-1:
                # Recess doors break up long blank side walls. No extra
                # boxes are added in the path of the racing car or camera.
                for e in np.arange(57, b-a-8, 96):
                    k = np.searchsorted(s,e)
                    foot = toe[k:k+2]-normal[k:k+2]*.197
                    mesh.strip(foot+UP*.94,foot+UP*3.50,np.array([0.,1.]),
                               0.,1.,-normal[k:k+2],(.156,.247,.262),EXIT)
                    # The narrow lightbox is proud of the recess, visible
                    # from both directions. The centre of the carriageway
                    # stays clear, including at the inside of each turn.
                    near = foot[0]*.67+foot[1]*.33
                    far = foot[0]*.33+foot[1]*.67
                    lip = np.array([near,far])-normal[k:k+2]*.071
                    axis = unit(normal[k:k+2].mean(axis=0)[None,:])[0]
                    mesh.strip(lip+UP*3.53,lip+UP*4.26,np.array([0.,1.]),
                               1.,2.,-axis,(.062,.45,.302),EXIT)
        for k,direction in ((0, -1),(-1, 1)):
            outward = np.cross(UP, r[k])*direction
            q = np.stack([top[k]-reach[k]-r[k]*.45,top[k]+reach[k]+r[k]*.45])
            mesh.strip(q,q+UP*.66,np.array([-w[k],w[k]]),0.,.66,outward,
                       (.525,.551,.533),LINTEL)
    return mesh


def build(src, out):
    t = Survey(src)
    out.mkdir(parents=True, exist_ok=True)
    report = {'spans': t.tunnels}
    for key, make in [('deck',deck), ('bores',bores)]:
        report[key] = make(t).write(out/(key+'.npz'))
        print(key,report[key]['faces'])
    assert sum(report[key]['faces'] for key in ('deck','bores')) < 185_000
    (out/'infrastructure.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('src',type=Path)
    cli.add_argument('out',type=Path)
    args=cli.parse_args()
    build(args.src,args.out)
