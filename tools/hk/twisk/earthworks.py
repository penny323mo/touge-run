"""Tie cut faces, drains, trail flights and river banks to the same continuous TIN."""
from dataclasses import dataclass
from xml.etree import ElementTree as ET
from zipfile import ZipFile

import numpy as np
import shapely as sh

from geo import Frame, local, rows, smooth, unit


# The field study identifies Kwong Pan Tin and the outlook. Other short sections
# interpret VC linework and the measured change in level beyond the road shoulder.
CUTS = ((106,145,1),(157,199,1),(257,292,1),(1068,1125,1),(1389,1431,1),
        (1816,1861,1),(2388,2422,1),(2429,2467,1),(2864,2917,1),(3012,3052,1),
        (3507,3539,-1),(3566,3624,-1),(3804,3841,1),(4244,4290,-1),
        (4391,4435,-1),(4658,4705,-1),(5660,5713,1),(5931,6010,1),(6244,6288,1),
        (6472,6501,1),(6510,6555,-1),(6591,6644,1),(7285,7408,1),(7441,7468,1),
        (8858,8938,1),(10276,10332,1))


def key(xz):
    q = np.rint(xz*256).astype(np.int64)
    return q[...,0] * (1<<26) + q[...,1]


@dataclass
class Bank:
    start: int
    end: int
    side: int
    frame: Frame
    height: np.ndarray | None = None

    def at(self,gap):
        return self.frame.at(self.side*(self.frame.w+gap))


def channels(road, study, bridges):
    """Read only surveyed RV linework beside the five crossings. No invented river path."""
    ids = {}
    for row in rows(study/"survey/nearby.csv"):
        s = float(row["s_m"])
        if row["type"]=="RV" and any(a-6<s<b+6 for a,b in bridges):
            ids.setdefault(row["sheet"],set()).add(row["id"])
    zone = sh.union_all([sh.Point(road.frame((a+b)*.5).xz).buffer(38) for a,b in bridges]).difference(road.corridor(1.56))
    lines = []
    for sheet,keys in ids.items():
        with ZipFile(study/"ib1000"/(sheet+".zip")) as z:
            layer = next(p for p in z.namelist() if p.endswith("/CartoHydroLine.gml"))
            doc = ET.fromstring(z.read(layer))
        for feature in doc.findall("{*}featureMember"):
            if feature[0].findtext("{*}CARTOHYDROLINEID") not in keys:
                continue
            for coords in feature.findall(".//{*}posList"):
                en = np.fromstring(coords.text,sep=" ").reshape(-1,3)[:,[1,0]]
                geo = sh.LineString(local(en)).simplify(.245).intersection(zone)
                lines.extend(part.segmentize(1.62) for part in sh.get_parts(geo) if part.length>1.)
    if not lines:
        raise ValueError("No CartoHydroLine RV linework at mapped crossings")
    return lines


class Earthworks:
    def __init__(self, road, study, bridges):
        self.cuts = [Bank(a,b,k,road.frame(np.linspace(a,b,round((b-a)/2.62)+1))) for a,b,k in CUTS]
        self.banks = channels(road,study,bridges)
        self.decks = [road.frame(np.arange(a-5,b+5,.94)) for a,b in bridges]
        self.chutes = sh.union_all(self.banks).buffer(.85)
        self.flights = {}
        for s,depth in ((6296,10.1),(4264,5.98)):
            f = road.frame(s)
            a = f.at(f.w+1.47)
            self.flights[s] = (a,a+f.right*depth+f.forward*.63)

    def nodes(self):
        nodes = [cut.at(gap) for cut in self.cuts for gap in (1.43,2.25,2.74,3.91)]
        nodes.extend(f.at(k*(f.w+1.16)) for f in self.decks for k in (-1,1))
        for line in self.banks:
            for d in (-1.23,0.,1.23):
                nodes.append(sh.get_coordinates(line.offset_curve(d,quad_segs=1)))
        for a,b in self.flights.values():
            u = unit(b-a)
            right = np.array([u[1],-u[0]])
            for d in (-1.71,-.79,0.,.79,1.71):
                nodes.append(np.linspace(a,b,13) + d*right)
        return nodes

    def grade(self, road, raw, y, xz, s, off):
        f = road.frame(s)
        gap = abs(off)-f.w
        keys = key(xz)

        def mapped(q):
            k = key(q)
            indices = np.searchsorted(keys,k)
            if not (keys[indices]==k).all():
                raise ValueError("Missing surveyed tie-in point")
            return raw[indices]

        # Ease isolated cliffs immediately behind a kerb, retaining the true
        # mountain profile behind the short graded transition.
        cap = np.maximum(0.,gap-1.36)*1.42+.15
        y -= np.maximum(0.,y-f.y-cap)*(1-smooth(gap,3.3,6.6))
        near = np.where((gap>1.55)&(gap<48))[0]
        bank = sh.STRtree(self.banks)
        points = sh.points(xz[near])
        d = sh.distance(points,bank.geometries[bank.nearest(points)])
        y[near] -= .31*(1-smooth(d,.08,1.72))*smooth(gap[near],1.55,3.9)
        for cut in self.cuts:
            a,b,k = cut.start,cut.end,cut.side
            q = cut.frame
            support = mapped(cut.at(3.91)) - q.y
            smooth_rise = np.convolve(np.pad(support,2,mode="edge"),[.1,.22,.36,.22,.1],mode="valid")
            limit = 1.56 if a in (106,157,257,1816,2388,2864,3012,4244,6472,7441) else 2.24
            cut.height = np.clip(smooth_rise*.64 + (.52 if a==1389 else .068),.51,limit)
            cut.height *= .42+.58*smooth(np.minimum(q.s-a,b-q.s),0.,5.4)
            idx = np.where((s>a-2.8)&(s<b+2.8)&(off*k>0)&(gap<5.47))[0]
            t,g = s[idx],gap[idx]
            h = np.interp(t,q.s,cut.height)
            # All toe lines and drain inverts share the low graded shoulder.
            # The back lip of the coping keys into the rising bank at +2.74 m.
            rise = -.30+(h+.431)*smooth(g,1.85,2.71)
            blend = (1-smooth(g,2.78,5.45))*smooth(np.minimum(t-a,b-t),-2.75,0.)
            y[idx] += (f.y[idx]+rise-y[idx])*blend
        for station,(a,b) in self.flights.items():
            u = unit(b-a)
            v = np.array([u[1],-u[0]])
            length = np.linalg.norm(b-a)
            x,z = (xz-a) @ u,(xz-a) @ v
            y0 = road.frame(station).y-.30
            lift = np.clip(mapped(b)-y0,.71,length*.59)
            flat = y0+lift*np.clip(x/length,0,1)
            weight = ((1-smooth(abs(z),.81,1.73))*smooth(np.minimum(x,length-x),-1.25,0)
                      * smooth(gap,1.13,1.47))
            y += (flat-y)*weight
        return y


def keyed_edge(ground, xz, level, depth=.095):
    """Bury the *whole* linear panel edge, including crossings of terrain edges.

    Compare affine heights at both ends of each clipped fragment in plan. A
    negative depth instead keeps the entire edge that far above the ground.
    """
    p,q = xz[:-1],xz[1:]
    segments = sh.linestrings(np.stack([p,q],axis=1))
    rid,tid = ground.tree.query(segments,predicate="intersects")
    overlaps = sh.intersection(segments[rid],ground.tree.geometries[tid])
    xy,group = sh.get_coordinates(overlaps,return_index=True)
    idx = rid[group]
    dif = q-p
    w = np.sum((xy-p[idx])*dif[idx],axis=1)/np.sum(dif[idx]**2,axis=1)
    a = ground.p[ground.i[tid[group],0]]
    n = ground.normals[tid[group]]
    grade = a[:,1] - np.sum((xy-a[:,[0,2]])*n[:,[0,2]],axis=1)/n[:,1]
    delta = level[idx]*(1-w) + level[idx+1]*w-grade+depth
    sign = np.sign(depth)
    correction = np.zeros(len(level))
    for side in (0,1):
        np.maximum.at(correction,idx+side,delta*sign)
    return level-sign*correction
