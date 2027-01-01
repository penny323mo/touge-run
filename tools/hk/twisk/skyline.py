"""Layered polar reflection data for the Nam Fung Centre.

Trace the existing survey meshes offline. The three overlapping cylinders
approximate parallax across the glass. RGBA holds hillside, masonry, air
and coverage, not a picture of one particular sky or time of day.
"""
import argparse
from pathlib import Path

import numpy as np


WIDTH, HEIGHT = 768, 96
SLOPE = .88
# Match glass_horizon in twisk_buildings.gdshaderinc. Absolute metres.
ORIGIN = np.array([-418.,56.,236.])
BANDS = ((64.,395.),(315.,940.),(775.,np.inf))


def candidates(triangles,width):
    """Bearings crossing an edge in plan, including faces spanning the origin."""
    a = triangles.reshape(-1,3)
    b = np.roll(triangles,-1,axis=1).reshape(-1,3)
    x,z = a[:,0],a[:,2]
    u,v = b[:,0],b[:,2]
    det = x*v-z*u
    # Orient in increasing azimuth, including across the 0/2pi seam.
    first = np.arctan2(z,x)
    last = np.arctan2(v,u)
    theta = np.where(det>=0,first,last)
    swept = (np.abs(det)>1.e-9)*np.mod(np.where(det>=0,last-first,first-last),2*np.pi)
    scale = width/(2*np.pi)
    begin = np.ceil(theta*scale-.5).astype(int)
    count = np.ceil((theta+swept)*scale-.5).astype(int)-begin
    edge = np.repeat(np.arange(len(a)),count)
    column = (np.arange(len(edge))+np.repeat(begin+count-np.cumsum(count),count))%width
    key = np.unique((edge//3)*width+column)
    return np.divmod(key,width)


def rays(triangles,width=WIDTH,height=HEIGHT):
    """Nearest face and horizontal distance per ray in each depth band.

    Project a triangle through the origin. Its inverse maps a direction to
    barycentric coordinates divided by depth. For a given column all three
    components are linear functions of slope, so only visit covered pixels.
    """
    a,b,c = triangles.transpose(1,0,2)
    adj = np.stack((np.cross(b,c),np.cross(c,a),np.cross(a,b)),axis=1)
    determinant = (adj[:,0]*a).sum(1)
    face,x = candidates(triangles,width)
    valid = np.abs(determinant[face])>1.e-9
    face,x = face[valid],x[valid]
    bearing = (x+.5)*2.*np.pi/width
    inv = adj[face]/determinant[face,None,None]
    offset = inv[:,:,0]*np.cos(bearing[:,None])+inv[:,:,2]*np.sin(bearing[:,None])
    step = inv[:,:,1]
    cut = np.divide(-offset,step,out=np.zeros_like(step),where=step!=0.)
    low = np.maximum(-.5*SLOPE,np.where(step>0.,cut,-np.inf).max(axis=1))
    high = np.minimum(.5*SLOPE,np.where(step<0.,cut,np.inf).min(axis=1))
    inside = (low<=high)&np.all((step!=0.)|(offset>=0.),axis=1)
    start = np.ceil((low[inside]/SLOPE+.5)*height-.5).astype(int)
    stop = np.floor((high[inside]/SLOPE+.5)*height+.5).astype(int)
    runs = stop-start
    line = np.repeat(np.flatnonzero(inside),runs)
    y = np.arange(len(line))+np.repeat(stop-np.cumsum(runs),runs)
    slope = ((y+.5)/height-.5)*SLOPE
    reciprocal = offset.sum(1)[line]+slope*step.sum(1)[line]
    d = np.divide(1.,reciprocal,out=np.full_like(slope,np.inf),where=reciprocal>0.)
    index = y*width+x[line]
    hit = np.full((len(BANDS),height,width),-1,dtype=np.int32)
    depth = np.full_like(hit,np.inf,dtype=float)
    for k,(near,far) in enumerate(BANDS):
        pick = np.flatnonzero((d>=near)&(d<far))
        pixels = index[pick]
        np.minimum.at(depth[k].ravel(),pixels,d[pick])
        front = pick[d[pick]==depth[k].ravel()[pixels]]
        hit[k].ravel()[index[front]] = face[line[front]]
    return hit,depth


def bake(folder):
    patches,shades,stone = [],[],[]
    for name in ("district","terrain","hills"):
        with np.load(folder/(name+".npz"),allow_pickle=False) as layer:
            i = layer["i"]
            vertices = layer["p"][i]-ORIGIN
            normal = layer["n"][i].mean(1)
            rgb = layer["c"][i,:3].mean(1)
            material = layer["c"][i[:,0],3]
        if name=="district":
            glass = vertices[material==22].reshape(-1,3)
            if (len(glass)<12 or np.linalg.norm(glass[:,[0,2]],axis=1).max()>=BANDS[0][0]
                    or abs(glass[:,1].max()+ORIGIN[1]-99.)>.1):
                raise ValueError("Check Nam Fung glazing against the probe")
            # A shaded return and a bright panel must stay distinguishable.
            light = (.54+.29*normal[:,0]+.32*normal[:,1])*(.31+.69*rgb.mean(1))
            solid = np.ones(len(i),dtype=bool)
        else:
            # Retain natural slope contrast and clear cuts in the green hillside.
            light = .24+.38*normal[:,1]+.29*normal[:,0]-.16*normal[:,2]
            solid = np.isin(material,[2,3,7]) if name=="terrain" else np.zeros(len(i),bool)
        patches.append(vertices)
        shades.append(np.clip(light,.09,.96))
        stone.append(solid)
    # Resolve thin edges before packing. Transparent pixels contribute zero.
    hit,depth = rays(np.concatenate(patches),2*WIDTH,2*HEIGHT)
    mask = hit>=0
    air = np.minimum(.91,1.-np.exp(-depth[mask]/1660.))
    weight = np.concatenate(shades)[hit[mask]]*(1.-air)
    built = np.concatenate(stone)[hit[mask]]
    out = np.zeros((*hit.shape,4))
    out[mask] = np.stack((weight*~built,weight*built,air,np.ones_like(air)),axis=1)
    return out.reshape(len(BANDS),HEIGHT,2,WIDTH,2,4).mean(axis=(2,4))


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("scene",type=Path,help="Verified NPZ scene")
    cli.add_argument("output",type=Path,help="Raw RGBA8 polar layers")
    args = cli.parse_args()
    field = bake(args.scene)
    for band,layer in zip(BANDS,field):
        print("range",band,"coverage",round(layer[:,:,3].mean(),4))
    with args.output.open("xb") as f:
        f.write(np.rint(field*255.).astype("u1").tobytes())
