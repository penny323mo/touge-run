"""Low-cost extruded metalwork for the event boards, in survey coordinates."""
import numpy as np

from lettering import rectangle_uv, tile

UP = np.array((0., 1., 0.))
WHITE = np.array((.82, .82, .775))
RAIL = np.array((.53, .60, .61))
STEEL = np.array((.38, .44, .45))
DARK = np.array((.195, .25, .26))
INK = (1., 1., 1.)
UNIT = np.eye(3)


def corners():
    """Unit box. Vertex order is top left, top right, bottom right, bottom left."""
    out = []
    for normal in (UNIT[2], UNIT[0], -UNIT[2], -UNIT[0], UP, -UP):
        v = UP if normal[1] == 0 else UNIT[2]
        u = np.cross(v, normal)
        out.append([normal-u+v, normal+u+v, normal+u-v, normal-u-v])
    return np.asarray(out)*.5


BOX = corners()
TINT = np.array((1., .92, .79, .92, 1.04, .67))[:, None]
FACE_INDICES = np.array([[0, 1, 2], [0, 2, 3]])


class Mesh:
    def __init__(self, rects):
        self.rects = rects
        self.p, self.uv, self.c = [], [], []
        self.count = 0
        self.groups = []

    def quads(self, pts, rgb, key=None, span=(0., 1.), roadside=None):
        pts = np.asarray(pts).reshape(-1, 4, 3)
        self.p.append(pts)
        n = len(pts)
        col = np.empty((n, 4, 4))
        col[:, :, :3] = np.broadcast_to(rgb, (n, 3))[:, None, :]
        col[:, :, 3] = 2 if key else 0
        if roadside is not None:
            # UV addresses the shared artwork. The vertex colour of the
            # wall strip addresses the road's solar map, in both events.
            assert n == 1 and key in ('left', 'right')
            s, lateral = roadside
            quarter = np.rint(s*4.).astype(int)
            assert quarter.min() >= 0 and quarter.max() < 65536
            assert np.max(abs(lateral)) < 8.
            endpoints = np.c_[quarter//256, quarter % 256, (lateral+8.)*(255./16.)]
            col[0, :, :3] = np.rint(endpoints[[0, 1, 1, 0]])/255.
            col[:, :, 3] = 3
        self.c.append(col)
        uv = np.zeros((n, 4, 2))
        if key:
            uv[:] = rectangle_uv(self.rects[key], *span)
        self.uv.append(uv)
        self.count += 2*n

    def record(self, kind, **info):
        first = self.groups[-1]['end'] if self.groups else 0
        self.groups.append(dict(kind=kind, start=first, end=self.count, **info))

    def export(self, path):
        p = np.concatenate(self.p)
        # Use the geometric normal of the first face. The fitted arrows are
        # split every two metres so they follow a convex wall through a bend.
        n = np.cross(p[:, 2]-p[:, 0], p[:, 1]-p[:, 0])
        n /= np.linalg.norm(n, axis=1)[:, None]
        faces = np.arange(len(p))[:, None, None]*4+FACE_INDICES
        np.savez(path, p=p.reshape(-1, 3).astype('f4'), n=np.repeat(n, 4, axis=0).astype('f4'),
                 uv=np.concatenate(self.uv).reshape(-1, 2).astype('f4'),
                 c=np.concatenate(self.c).reshape(-1, 4).astype('f4'), i=faces.reshape(-1, 3).astype('i4'))
        assert self.count == 2*len(p) and self.count < 25_000


class Frame:
    """Local +X is display right. +Z faces the approaching driver."""
    def __init__(self, mesh, q, i, direction):
        self.mesh = mesh
        self.basis = np.array((q.r[i]*direction, UP, -q.f[i]*direction))
        self.origin = q.p[i]

    def box(self, center, size, rgb, angle=0.):
        pts = BOX*np.asarray(size)
        if angle:
            c, s = np.cos(angle), np.sin(angle)
            pts = pts @ np.array([[c, s, 0.], [-s, c, 0.], [0., 0., 1.]])
        self.mesh.quads((pts+center)@self.basis+self.origin, TINT*rgb)

    def brace(self, a, b, z, thickness, rgb):
        x, y = (np.asarray(a)+b)*.5
        dx, dy = np.asarray(b)-a
        self.box((x, y, z), (np.hypot(dx, dy), thickness, thickness),
                 rgb, np.arctan2(dy, dx))

    def board(self, center, size, key):
        # The seam is on the back of the rail. The face is proud of the metal
        # to avoid z-fighting when sampled obliquely on the compressed web mesh.
        x, y, z = center
        w, h, d = size
        self.box((x, y, z-d*.5), size, STEEL)
        face = BOX[0]*(w, h, 0.)+(x, y, z+.012)
        self.mesh.quads(face@self.basis+self.origin, INK, key)


def overhead(mesh, q, gate, cut_height):
    i = int(round(gate.station/q.s[1]))
    a = Frame(mesh, q, i, gate.direction)
    half = q.w[i]
    cut = q.kind[i] == 'cutting'
    # On the Ginza descent the coping is higher than the gantry.
    # Seat channel posts on the inner cap of the concrete safety barrier.
    deep = bool(cut and cut_height[i] >= 4.)
    lower = .905 if deep else (cut_height[i] if cut else .67)
    width = half+(.119 if deep else .56)
    post = .105 if deep else .22
    # Reinforced shoes bolt to the outside of the deck or the top of a cut.
    for side in (-1, 1):
        x = side*width
        if cut:
            a.box((x, lower+.036, 0.), (.119 if deep else .28, .10, .43), STEEL)
        else:
            a.box((side*(half+.528), .741, 0.), (.302, .29, .44), STEEL)
            a.box((side*(half+.528), .865, 0.), (.31, .041, .47), RAIL)
        a.box((x, (lower+7.12)/2, 0.), (post, 7.12-lower, .29), WHITE)
        for y in (lower+.16, 4.57, 6.84):
            a.box((x, y, 0.), (post+.012, .077, .315), RAIL)
        a.brace((x, 5.66), (side*(width-.92), 6.66), 0., .16, WHITE)
        a.box((x, 7.09, 0.), (post+.014, .116, .326), RAIL)
    span = width-.107 if deep else width
    # Box girder, inspected from below on approach and through the rear view.
    a.box((0., 6.82, 0.), (2*span+.28, .47, .32), WHITE)
    a.box((0., 6.63, -.017), (2*span+.29, .097, .353), RAIL)
    a.box((0., 6.17, -.19), (2*span+.16, .105, .133), STEEL)
    # Service walkway with a thin handrail and alternating Warren braces.
    a.box((0., 6.14, -.375), (2*span+.12, .077, .49), RAIL)
    a.box((0., 7.14, -.60), (2*span+.158, .046, .05), WHITE)
    a.box((0., 6.696, -.60), (2*span+.14, .036, .045), RAIL)
    xs = np.linspace(-width, width, int(np.ceil(width/.85))+1)
    for j, x in enumerate(xs):
        a.box((x, 6.64, -.60), (.048, 1.03, .059), RAIL)
        if j:
            ya, yb = (6.19, 6.81) if j % 2 else (6.81, 6.19)
            a.brace((xs[j-1], ya), (x, yb), -.26, .071, STEEL)
    for x in (-2.92, -1.16, 1.16, 2.92):
        a.box((x, 6.46, .205), (.104, 1.96, .13), RAIL)
        a.box((x, 6.89, .08), (.13, .14, .35), DARK)
    a.board((0., 6.52, .361), (6.56, 2.05, .11), tile(gate))
    if gate.advisory:
        for x in (-1.71, 1.71):
            a.box((x, 7.53, -.08), (.104, 1.26, .102), STEEL)
        a.board((0., 8.015, .141), (4.65, .738, .24), 'advisory')
    mesh.record('gantry', **gate.record(), cut=bool(cut), barrier=deep)


def marker(mesh, q, i, side, direction):
    f = Frame(mesh, q, i, direction)
    x = side*direction*(q.w[i]+.53)
    # Raise the lowest edge above the sight line from a low cockpit over
    # the 3.45 m noise screen. Leave the 5.66 m stacked deck clear.
    lift = .45
    f.box((x, 2.47+lift*.5, -.04), (.091, 3.65+lift, .11), RAIL)
    f.box((x-side*direction*.044, .738, -.04), (.242, .265, .25), STEEL)
    f.box((x, 3.869+lift, .013), (.58, .061, .092), RAIL)
    f.box((x, 4.36+lift, .013), (.58, .061, .092), RAIL)
    f.board((x, 4.10+lift, .117), (.84, 1.01, .082),
            'shield' if direction == 1 else 'reverse_shield')
    mesh.record('marker', station=round(q.s[i], 3), side=side, direction=direction)


def bridge_markers(mesh, q, i, direction):
    """Identify the road below without suggesting a driveable exit."""
    f = Frame(mesh, q, i, direction)
    for side, key, width in [(-1, 'bridge', 1.81), (1, 'origin', 2.36)]:
        x = side*(q.w[i]+.56)
        f.box((x, .744, 0.), (.36, .28, .29), STEEL)
        f.box((x, 2.345, 0.), (.108, 3.30, .12), RAIL)
        # Hang the wide side plates outboard. The post and brace
        # stay over the fascia, clear of the full-height lane prism.
        centre = side*(q.w[i]+.23+width*.50)
        for h in (3.54, 3.87):
            f.box((centre, h, .076), (width*.86, .06, .092), STEEL)
        f.brace((x, 2.90), (centre, 3.54), .032, .058, RAIL)
        f.board((centre, 3.70, .182), (width, width*52/mesh.rects[key][2], .08), key)
        mesh.record('riverside', station=round(q.s[i], 3), side=side*direction,
                    direction=direction, title=key)


def confirmation(mesh, q, i, direction):
    """White portal above the former exit. Both lanes stay on the ring."""
    a = Frame(mesh, q, i, direction)
    width = q.w[i]+.57
    for side in (-1, 1):
        x = side*width
        a.box((x, .744, 0.), (.39, .28, .56), STEEL)
        a.box((x, .836, 0.), (.42, .066, .613), RAIL)
        a.box((x, 4.218, 0.), (.232, 6.876, .36), WHITE)
        for h in (1.19, 5.51, 7.57):
            a.box((x, h, 0.), (.25, .105, .39), RAIL)
        a.brace((x, 6.48), (side*(width-.78), 7.27), 0., .24, WHITE)
    a.box((0., 7.41, 0.), (2*width+.23, .47, .37), WHITE)
    a.box((0., 7.21, 0.), (2*width+.25, .077, .441), RAIL)
    a.box((0., 7.65, 0.), (2*width+.29, .081, .47), RAIL)
    # Inspection brackets, with small projections visible from below.
    for x in np.linspace(.35-width, width-.35, 13):
        a.box((x, 7.45, 0.), (.064, .82, .403), RAIL)
        a.box((x, 7.72, 0.), (.083, .153, .426), WHITE)
    for x in (-1.71, -.69, .22, 1.74):
        a.box((x, 6.47, .209), (.118, 1.97, .128), STEEL)
    shield = 'shield' if direction == 1 else 'reverse_shield'
    a.board((-1.235, 6.484, .358), (1.602, 1.928, .119), shield)
    a.board((.854, 6.484, .358), (2.405, 1.928, .119), 'mainline')
    mesh.record('confirmation', station=round(q.s[i], 3), direction=direction)


def chevrons(mesh, q, lo, hi, side, direction):
    """Two adjacent wall sections per graphic. Preserve image handedness on either wall."""
    # On the right wall increasing station is visually left. Reverse the
    # texture for reverse driving without mirroring the mesh or the city.
    key = 'left' if side*direction > 0 else 'right'
    for i in range(lo, hi):
        ids = np.array([i+1, i] if side > 0 else [i, i+1])
        normal = q.r[ids]*side
        foot = q.p[ids]+(q.w[ids, None]+.091)*normal
        face = foot+.911*UP
        cap = foot+1.643*UP
        back = .068*normal
        u = .5 * (((i-lo) % 2) if side < 0 else (1-(i-lo) % 2))
        mesh.quads([cap[0], cap[1], face[1], face[0]], INK, key, (u, u+.5),
                   roadside=(q.s[ids], side*q.w[ids]))
        a, b = cap+back
        c, d = face+back
        mesh.quads([[a, b, cap[1], cap[0]], [b, a, c, d]], [RAIL, STEEL])
        if (i == lo and side < 0) or (i == hi-1 and side > 0):
            mesh.quads([a, cap[0], face[0], c], STEEL)
        if (i == hi-1 and side < 0) or (i == lo and side > 0):
            mesh.quads([cap[1], b, d, face[1]], STEEL)
    mesh.record('turn', first=round(q.s[lo], 3), last=round(q.s[hi], 3),
                side=side, direction=direction, arrow=key, panels=int((hi-lo)//2))
