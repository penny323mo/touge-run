"""Route Twisk's managed roadside trees. The register is not a forest census.

© Hong Kong SAR Government, Highways Department via CSDI. See reduce_trees.py
for the source, use terms, area, columns, response hashes and offline reduction.
"""
from collections import defaultdict
from pathlib import Path

import numpy as np
import shapely as sh

from geo import digest, local, smooth
from layout import BRIDGES


REGISTER = Path(__file__).resolve().parents[1]/"data"/"hyd_tree_register.csv"
REGISTER_SHA256 = "d03d3ecabe6610173cff5a73eb8c5baba7816d3125acc260c39b32a4173acea0"


def observations():
    if digest(REGISTER)!=REGISTER_SHA256:
        raise ValueError("Unexpected Route Twisk HyD register")
    return np.genfromtxt(REGISTER,delimiter=",",skip_header=1)


def on_cut(s, off, gap, rise):
    """Reserve only the exposed part of the C362 face, below the upper woodland."""
    return (s>=34.) & (s<=159.) & (off>0) & (gap<8.3) & (rise<10.)


def substitutions(old, diameters, stations, sides, available, q, width, s, off):
    """Pair one nearby synthetic tree to each accepted root, on the correct arm.

    Use the same minimum stem separation as the original woodland. Check both
    remaining stems and newly planted neighbours, including opposite bend arms.
    """
    points = sh.points(q)
    survey = sh.STRtree(points)
    i,j = sh.STRtree(sh.points(old)).query(points,predicate="dwithin",distance=7.5)
    distance = np.linalg.norm(q[i]-old[j],axis=1)
    conflicts = defaultdict(set)
    for k in np.where(distance<.165*(width[i]+diameters[j])+.46)[0]:
        conflicts[i[k]].add(j[k])
    allowed = available[j] & (off[i]*sides[j]>0) & (abs(s[i]-stations[j])<9.)
    candidates = np.where(allowed)[0]
    order = np.lexsort((j[candidates],i[candidates],distance[candidates]))
    placed = set()
    removed = set()
    chosen = []
    for k in candidates[order]:
        root,slot = i[k],j[k]
        if slot in removed or root in placed:
            continue
        if any(other!=slot and other not in removed for other in conflicts[root]):
            continue
        # A 15.4 m crown can meet one of the same size within 5.55 m.
        nearby = survey.query(points[root],predicate="dwithin",distance=5.6)
        if any(other in placed and
               np.linalg.norm(q[root]-q[other])<.165*(width[root]+width[other])+.46
               for other in nearby):
            continue
        chosen.append(k)
        placed.add(root)
        removed.add(slot)
    return i[chosen],j[chosen]


def registered_edge(road, ground, exclusion, walls, trees):
    records = observations()
    q = local(records[:,1:3])
    s,off = road.closest(q)
    frame = road.frame(s)
    y,n = ground.sample(q,normals=True)
    gap = abs(off)-frame.w
    # TR_LEVEL is a check on the registered ground level. Never put a tree
    # from a neighbouring deck on this slope, or use TR_LEVEL as the mesh Y.
    grade = abs(y-records[:,5])<2.5
    valid = grade & (gap>2.45) & (n[:,1]>.37) & ~on_cut(s,off,gap,y-frame.y)
    for a,b in BRIDGES:
        valid &= (s<a-2.) | (s>b+2.)
    pts = sh.points(q)
    free = sh.distance(pts,exclusion.geometries[exclusion.nearest(pts)])
    wall = sh.distance(pts,walls.geometries[walls.nearest(pts)])
    # Retain the original high crowns. Every *new* crown clears the entire
    # expanded ribbon in plan, with extra room for the wind and grade changes.
    ribbon = sh.STRtree(sh.polygons(road.panels(.75)[:,:,[0,2]]))
    edge = sh.distance(pts,ribbon.geometries[ribbon.nearest(pts)])
    h,w = records[:,3],records[:,4]
    width = np.minimum.reduce([w,1.5*h,(edge-.11)/.615,(free-.18)/.615,np.full(len(w),15.4)])
    saddle = smooth(s,6320,6500)*(1-smooth(s,6600,6750))
    height = np.minimum.reduce([h,2.10*width,17.4-8.*saddle])
    # Avoid squeezing a very large tree into a gap or stretching a sparse
    # upright stem into a narrow broadleaf spire. Keep its local neighbour.
    valid &= (wall>np.maximum(.64,.135*width+.10)) & (width>2.05) & (width>=w*.70) & (height>=3.) & (height>=h*.65)
    old = trees[:,[0,2]]
    stations,sides = road.closest(old)
    bank = road.frame(stations)
    cut = on_cut(stations,sides,abs(sides)-bank.w,trees[:,1]-bank.y)
    high = np.isfinite(road.crown_ceiling(old,trees[:,4]*.615))
    available = ~cut & ~high & (abs(sides)<=18.) & (stations>9.) & (stations<road.length-8.)
    keep = np.where(valid)[0]
    report = {"register_sha256":REGISTER_SHA256,"observations":len(records),
              "level_matches":int(grade.sum()),"eligible":len(keep),"survey_roots":0,
              "unchanged_dimensions":0,"local_scale_changes":0,
              "uncovered_cut":int(cut.sum()),"original_overhead":int(high.sum())}
    if not len(keep):
        return trees[~cut],report
    ix,slots = substitutions(old,trees[:,4],stations,sides,available,
                             q[keep],width[keep],s[keep],off[keep])
    picked = keep[ix]
    # Keep the azimuth and colour of each replaced tree. The game model uses
    # one broadleaf mesh. Species and exact crown outline are not identified.
    trees[slots,:5] = np.column_stack([q[picked,0],y[picked],q[picked,1],height[picked],width[picked]])
    # Other local woodland is uncounted. Taper its proportions towards the
    # closest measured neighbour, without widening crowns or moving roots.
    available[slots] = False
    anchors = sh.STRtree(pts[keep])
    nearest = keep[anchors.nearest(sh.points(old))]
    dist = np.linalg.norm(old-q[nearest],axis=1)
    use = available & (sides*off[nearest]>0) & (abs(stations-s[nearest])<13.) & (dist<12.)
    influence = (.54*(1.-smooth(dist[use],3.,12.)))[:,None]
    shape = trees[use,3:5]
    target = np.clip(records[nearest[use],3:5],shape*.57,shape)
    shape += influence*(target-shape)
    shape[:,0] = np.minimum(shape[:,0],shape[:,1]*2.10)
    # Report only changes that survive the five-decimal CSV representation.
    changed = np.any(np.round(shape,5)!=np.round(trees[use,3:5],5),axis=1)
    trees[use,3:5] = shape
    report.update(survey_roots=len(picked),local_scale_changes=int(changed.sum()),
                  unchanged_dimensions=int(np.sum((height[picked]==h[picked])&(width[picked]==w[picked]))))
    return trees[~cut],report
