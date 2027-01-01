"""Fit the two benches at Pak Tin Pa to the surveyed Route Twisk hillside.

GEO Report 200, section 2 and plates 4, 12–13. The 17 m dimension describes
the highest rock section, not the height of every cross section. Stations are
the plan survey, not elapsed distance in the game. Geometry is part of the
continuous TIN, including along both ends and at the retaining wall.
"""
import numpy as np

from geo import smooth

# Fence ends inferred from the CEDD inventory in HK80 and the 2004 plan.
# Do not turn the entire soil cutting above the footpath into rock.
S = [39, 47, 54, 62, 72, 83, 92, 102, 113, 123, 138, 151, 156]
TOE = [6.0, 3.12, 2.98, 3.16, 3.93, 4.29, 3.71, 3.10, 3.10, 3.16, 3.04, 3.05, 3.08]
RISE = [0., 8., 13.3, 15.9, 16.4, 15.2, 14.3, 13.7, 12.1, 10.4, 8.3, 4.6, 0.]
RUN = 1. / np.tan(np.deg2rad(56.))


def section(s):
    foot = np.interp(s,S,TOE)
    # Short irregularities where the channel follows jointed rock.
    foot += .117*np.sin(1.09*s)+.13*np.sin(.441*s-.6)
    climb = np.interp(s,S,RISE)
    tread = 2.15+.31*np.cos(.094*(s-50))
    first = np.minimum(.61*climb,6.93+.28*np.sin(.118*s))
    return foot,climb,tread,first


def ledges(road):
    """Add sub-sections across the drain, break of slope, tread and crest."""
    s = np.linspace(44.,151.,87)
    foot,climb,tread,first = section(s)
    bottom = first*RUN
    top = bottom+tread
    finish = climb*RUN+tread
    # Break up long regular facets within the two inclined faces. Keep the
    # lip and upper edge in register so there is an actual walkable bench.
    steps = np.array([bottom*.03,bottom*.29,bottom*.58,bottom*.79,bottom,
                      top,top+.31*(finish-top),top+.68*(finish-top),finish,finish+1.02])
    jitter = np.random.default_rng(362).uniform(-.39,.39,steps.shape)
    jitter[[0,4,5,8]] *= .19
    f = road.frame((s+jitter).ravel())
    return f.at(f.w+(foot+steps).ravel())


def grade(road,y,s,off):
    """Leave original heights under traffic, drains, the 106 m wall and park."""
    gap = off - road.frame(s).w
    subset = (s>39)&(s<156)&(gap>2.82)&(gap<21.)
    t,g = s[subset],gap[subset]
    foot,climb,tread,first = section(t)
    across = g-foot
    knee = first*RUN
    upper = knee+tread
    crest = climb*RUN+tread
    ledge = np.clip((across-knee)/tread,0,1)
    h = np.clip((across-ledge*tread)/RUN,0.,climb)
    # The ledge falls gently to its outer channel, with angular fracture
    # relief in the rock only. Keep the original toe on the wall contacts.
    breaks = np.minimum(abs(across-knee),abs(across-upper))
    tooth = np.sin(.83*t+1.14*h)*np.cos(1.78*h-.27*t)+.61*np.sin(2.4*t-.82*h)
    lip = .168*tooth*smooth(breaks,.05,.98)*smooth(across,.32,1.4)
    rise = .21+h+.084*ledge+lip
    w = (smooth(t,42,54)*(1.-smooth(t,128,154))*smooth(across,-.31,.85)
         *(1.-smooth(across-crest,-.48,2.71))*smooth(g,2.85,3.48))
    y[subset] += w*(road.frame(t).y+rise-y[subset])
    return y


def exposure(s,gap,off):
    """Store continuous rock and net masks on vertices, not material cuts."""
    right = off>0.
    foot,climb,tread,first = section(s)
    d = gap-foot
    end = climb*RUN+tread
    shoulder = smooth(s,41,53)*(1.-smooth(s,135,155))
    bare = right*shoulder*smooth(d,-.42,.74)*(1.-smooth(d-end,-1.25,.74))
    # Focus the remedial mesh on the upper batter near the central section.
    mesh = (smooth(s,55.,61.)*(1.-smooth(s,87.,94.))
            *smooth(d-first*RUN-tread,-.65,.54))
    return np.column_stack([bare,bare*mesh])
