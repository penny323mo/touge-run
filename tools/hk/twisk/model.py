"""Small offline solid modeller. XZ plans, absolute Y levels, metres throughout."""
from collections import defaultdict
import numpy as np
import shapely as sh

from geo import xyz, unit


UP = np.array([0.,1.,0.])
EAST = np.array([1.,0.])


def front(axis):
    """The face seen by a viewer for whom the plan axis points screen-right."""
    return np.array([-axis[1],axis[0]])


def screen_right(normal):
    return np.array([normal[1],-normal[0]])


def v3(plan):
    return np.array([plan[0],0.,plan[1]])


def point(plan, height):
    return np.array([plan[0],height,plan[1]])


def rectangle(centre, u, w, d):
    u = np.asarray(u)
    du,dv = u*(.5*w),front(u)*(.5*d)
    return np.array([centre-du-dv,centre+du-dv,centre+du+dv,centre-du+dv])


def vary(rgb, amount):
    return np.clip(np.asarray(rgb) * amount,0,1)


class Mesh:
    def __init__(self):
        self.groups = defaultdict(list)
        self.counts = defaultdict(int)
        self.section = "detail"

    def patch(self, points, normal, rgb, mat=0, uv=None, shade=None):
        """Defer winding until coordinates have been rounded to the real float32 grid."""
        q = np.asarray(points)
        if len(q) not in (3,4):
            raise ValueError("Triangular or quadrilateral faces only")
        if uv is None:
            u,v = np.linalg.norm(q[1]-q[0]),np.linalg.norm(q[-1]-q[0])
            uv = [(0,0),(u,0),(u,v),(0,v)] if len(q)==4 else [(0,0),(u,0),(0,v)]
        c = np.empty((len(q),4))
        c[:,:3] = rgb
        if shade is not None:
            c[:,:3] *= np.asarray(shade)[:,None]
        c[:,3] = mat
        self.groups[len(q)].append((q,normal,uv,c))
        self.counts[self.section] += len(q)-2

    def wall(self, a, b, base, top, outward, rgb, mat=0, shade=(.77,1.), uv0=(0.,0.)):
        bottom = np.broadcast_to(base,(2,))
        upper = np.broadcast_to(top,(2,))
        w = np.linalg.norm(b-a)
        uv = np.array([[0,bottom[0]],[w,bottom[1]],[w,upper[1]],[0,upper[0]]])
        uv += np.array([uv0[0],uv0[1]-min(bottom)])
        self.patch([point(a,bottom[0]),point(b,bottom[1]),point(b,upper[1]),point(a,upper[0])],
                   v3(outward),rgb,mat,uv=uv,shade=(shade[0],shade[0],shade[1],shade[1]))

    def panel(self, centre, axis, width, base, height, rgb, mat=0, shade=(.95,1.)):
        v = axis*(.5*width)
        self.wall(centre-v,centre+v,base,base+height,front(axis),rgb,mat,shade)

    def box(self, centre, axis, width, depth, base, height, rgb, mat=0,
            bottom=False, top=True, shade=(.82,1.)):
        q = rectangle(centre,axis,width,depth)
        normal = front(axis)
        for j,direction in enumerate((-normal,axis,normal,-axis)):
            self.wall(q[j], q[(j+1)%4], base, base+height, direction, rgb, mat, shade)
        if top:
            self.patch(xyz(q,base+height),UP,rgb,mat)
        if bottom:
            self.patch(xyz(q,base),-UP,vary(rgb,.69),mat)

    def beam(self, a, b, radius, rgb, mat=0, sides=5, end_radius=None, cap=False):
        """Square rails, tapered supports or round columns oriented in three dimensions."""
        a,b = np.asarray(a),np.asarray(b)
        direction = unit(b-a)
        if np.linalg.norm(direction)<.9:
            raise ValueError("Beam endpoints must differ")
        cross = np.cross(direction, UP if abs(direction[1])<.92 else [1,0,0])
        u = unit(cross)
        v = np.cross(direction,u)
        theta = np.arange(sides)*(2*np.pi/sides) + np.pi/sides
        ring = np.cos(theta[:,None])*u + np.sin(theta[:,None])*v
        low,high = a+radius*ring, b+(radius if end_radius is None else end_radius)*ring
        for j in range(sides):
            k = (j+1)%sides
            self.patch([low[j],low[k],high[k],high[j]],ring[j]+ring[k],rgb,mat,
                       shade=(.81,.81,1.,1.))
        if cap:
            for j in range(1,sides-1):
                self.patch([high[0],high[j],high[j+1]],direction,rgb,mat)

    def post(self, centre, base, h, radius, rgb, mat=0, sides=6, **kwargs):
        self.beam(point(centre,base),point(centre,base+h),radius,rgb,mat,sides,**kwargs)

    def roof(self, polygon, level, rgb, mat=0, underside=False):
        """Retain the footprint's concavity and any courtyard holes."""
        for tri in sh.get_parts(sh.constrained_delaunay_triangles(polygon)):
            xy = sh.get_coordinates(tri)[:3]
            y = level(xy) if callable(level) else level
            self.patch(xyz(xy,y), -UP if underside else UP,rgb,mat,uv=xy-xy[0])

    def arrays(self):
        """Exact face normals and outward clockwise triangles at final float precision."""
        output = defaultdict(list)
        offset = 0
        for count,items in self.groups.items():
            q,ref,uv,color = (np.asarray(v,dtype=np.float64) for v in zip(*items))
            q = q.astype(np.float32).astype(float)
            for selection in ([(0,1,2)] if count==3 else [(0,1,2),(0,2,3)]):
                points = q[:,selection,:]
                a,b,c = points.transpose(1,0,2)
                orientation = np.cross(c-a,b-a)
                keep = np.linalg.norm(orientation,axis=1) > 1e-7
                if not np.all(keep):
                    raise ValueError(f"{np.sum(~keep)} collapsed faces in detail model")
                flip = np.einsum('ij,ij->i',orientation,ref) < 0
                orientation[flip] *= -1.
                i = offset + np.arange(len(points)*3).reshape(-1,3)
                i[flip] = i[flip,::-1]
                output["i"].append(i)
                output["p"].append(points.reshape(-1,3))
                output["uv"].append(uv[:,selection,:].reshape(-1,2))
                output["n"].append(np.repeat(unit(orientation),3,axis=0))
                output["c"].append(color[:,selection,:].reshape(-1,4))
                offset += len(points)*3
        return {k:np.concatenate(v) for k,v in output.items()}


def save_arrays(path, arrays):
    """Atomic publication keeps the downstream baker from observing partial ZIP files."""
    data = {k:v.astype(np.int32 if k=="i" else np.float32) for k,v in arrays.items()}
    if len(data["p"]) == 3*len(data["i"]):
        # A pair of coplanar faces can share vertices only if its *entire*
        # float32 record matches, including normals, shade, UV and material.
        attrs = ("p","n","uv","c")
        values = np.column_stack([data[k] for k in attrs])
        _,index,remap = np.unique(values,axis=0,return_index=True,return_inverse=True)
        data["i"] = remap.ravel()[data["i"]].astype(np.int32)
        for k in attrs:
            data[k] = data[k][index]
    temp = path.with_suffix(".npz.part")
    with temp.open("wb") as stream:
        np.savez(stream,**data)
    temp.replace(path)
