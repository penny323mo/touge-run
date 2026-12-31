"""Place piers only where a shaft can reach the ground without crossing a lower path."""
import numpy as np
import shapely as sh
from circuit import field, right
from engineering import SLAB, STEEL
from mesh import CONCRETE, STONE, UP, xyz


class Obstructions:
    """A plan index of the other decks including their parapets."""
    def __init__(self, decks):
        footprints, low, high = [], [], []
        for d in decks:
            offset = d.cross*(d.w*.5+.12)[:, None]
            a, b = d.xy-offset, d.xy+offset
            footprints.extend(sh.polygons(np.stack((a[:-1], a[1:], b[1:], b[:-1]), axis=1)))
            low.extend(np.minimum(d.y[1:], d.y[:-1])-1.24)
            high.extend(np.maximum(d.y[1:], d.y[:-1])+1.03)
        self.blocks = sh.STRtree(footprints)
        self.low, self.high = field(low), field(high)

    def free(self, points, base, underside):
        a, b = self.blocks.query(sh.points(points), predicate='dwithin', distance=1.43)
        # Ignore the deck supported by this head and same-height plate joins.
        conflict = (self.high[b] > base[a]+.18) & (self.low[b] < underside[a]-1.38)
        free = np.ones(len(points), bool)
        free[a[conflict]] = False
        return free


class Supports:
    def __init__(self, mesh, c, ground, decks):
        self.mesh = mesh
        self.c = c
        self.ground = ground
        self.obstacles = Obstructions(decks)
        self.total = 0
        self.portals = 0
        self.tally = {}

    def foundations(self, pos):
        st, side, k = self.c.project(pos)
        y = self.ground.sample(pos)-2.2
        # A trench or street bridge can lie above a bare-earth return. Extend
        # the shaft to the actual bed, even when the source DEM spans a cut.
        deep = (self.c.kind[k] != 'deck') & (abs(side) < 35.)
        y[deep] = np.minimum(y[deep], self.c.sample(st[deep], self.c.y)-3.15)
        # Continue inside the waterline and below the smoothed terrain level.
        d, k = self.ground.bank.query(pos)
        return np.where(d < 4., np.minimum(y, self.ground.level[k]-.4), y)

    def shafts(self, p, t, base, end, widths, shade, pedestals):
        r = right(t)
        radius = r*(widths*.5)[:, None]
        mesh = self.mesh
        mesh.boxes(p-radius, p+radius, widths*.78, base, end,
                   shade, cap_top=False, cap_bottom=False)
        f = pedestals & (end-base > 3.5)
        a, b = p[f]-radius[f]*1.25, p[f]+radius[f]*1.25
        mesh.boxes(a, b, widths[f]*1.03, base[f], base[f]+1.7,
                   shade[f]*.87, STONE, cap_bottom=False)

    def heads(self, q, t, bottom, w, base, close, steel):
        """A trapezoidal inverted T with the cap tapered down to the shaft."""
        x = right(t)
        f = np.minimum(2.04, .95+.157*w)
        r = np.minimum(5.8, w*.405)
        depth = np.minimum(1.65, .41+.138*w)
        tint = np.broadcast_to(SLAB*.981, (len(q), 3)).copy()
        tint[steel] = STEEL[1]*1.14
        self.shafts(q, t, base, bottom-depth+.09, f, tint, close)
        m = self.mesh
        edge = t*np.minimum(f*.46, .89)[:, None]
        span = x*r[:, None]
        leg = x*(.5*f)[:, None]
        # Both faces of a splayed cap, their lower flanges and the end plates.
        for sign in (1., -1.):
            p = q+sign*edge
            m.quads(xyz(p-span, bottom-.41), xyz(p+span, bottom-.41), xyz(p+leg, bottom-depth),
                    xyz(p-leg, bottom-depth), tint*.92, CONCRETE, xyz(t*sign))
            m.quads(xyz(p-span, bottom-.41), xyz(p+span, bottom-.41), xyz(p+span, bottom+.08),
                    xyz(p-span, bottom+.08), tint, CONCRETE, xyz(t*sign))
            a, b = q+sign*span, q+sign*leg
            m.quads(xyz(a+edge, bottom-.41), xyz(a-edge, bottom-.41), xyz(b-edge, bottom-depth),
                    xyz(b+edge, bottom-depth), tint*.82, CONCRETE, -UP)
            m.quads(xyz(a+edge, bottom-.41), xyz(a-edge, bottom-.41),
                    xyz(a-edge, bottom+.08), xyz(a+edge, bottom+.08), tint*.91, CONCRETE, xyz(x*sign))
        self.total += len(q)

    def place(self, name, q, t, deck_y, width, depth, main=False):
        if not len(q):
            return
        c = self.c
        y = deck_y-depth
        s, off, k = c.project(q)
        near = (abs(off) < 70.) & (c.kind[k] != 'tunnel')
        foot = self.foundations(q)
        bridge = (abs(off) < c.half[k]+.48*width+1.7) & (y > c.y[k]+4.)
        available = self.obstacles.free(q, foot, y)
        # A portal or cantilever leg always sits outside the racing strip.
        shaft = (abs(off) > c.half[k]+.94+np.minimum(width*.405, 5.8)) | (y < c.y[k]-.62)
        use = (self.ground.sample(q) < y-1.75) & available & shaft & ~bridge
        use &= (abs(off) > 83.) | (c.kind[k] != 'tunnel')
        use &= (width > 3.2)
        index = np.arange(len(q))
        metal = ((index+int(main)) % 5 < 2) & near
        self.mesh.section('primary piers' if main else 'side piers')
        self.heads(q[use], t[use], y[use], width[use], foot[use],
                   near[use] & (index[use] % 2 == 0), metal[use])
        self.tally[name] = int(use.sum())
        elevated = bridge & (c.kind[k] != 'tunnel')
        if elevated.any():
            self.portals_over(s[elevated], off[elevated], y[elevated], width[elevated])

    def portals_over(self, s, off, y, w):
        c = self.c
        # Inverted steel L caps on the stacked section, with occasional portal
        # frames at skew spans. Preserve a generous vertical buffer over C1.
        a = c.position(s)
        t = c.sample(s, c.dir)
        r = right(t)
        span = c.sample(s, c.half)+2.34
        left, right_leg = a-span[:, None]*r, a+span[:, None]*r
        l0, r0 = self.foundations(left), self.foundations(right_leg)
        safe_l = self.obstacles.free(left, l0, y)
        safe_r = self.obstacles.free(right_leg, r0, y)
        i = np.arange(len(s))
        max_y = np.maximum(c.sample(s-3., c.y), c.sample(s+3., c.y))
        h = np.maximum(y-.82, max_y+5.65)
        use = (safe_l | safe_r) & (y > h+.20)
        both = safe_l & safe_r & ((i % 4 < 2) | (w > 11.))
        left_use = use & safe_l & (both | ~safe_r | (off <= .05))
        right_use = use & safe_r & (both | ~safe_l | (off > .05))
        self.mesh.section('portal piers')
        m = self.mesh
        tint = np.broadcast_to(STEEL[2]*1.035, (len(s), 3)).copy()
        tint[(i % 3) == 2] *= [.77, .87, .91]
        # Shorten the free end of the cantilever when a full portal is unnecessary.
        u = np.where(left_use, -span-.75, np.minimum(-1., off-.34*w))
        v = np.where(right_use, span+.75, np.maximum(1., off+.34*w))
        p, q = a+r*u[:, None], a+r*v[:, None]
        m.boxes(p[use], q[use], 1.65, h[use], y[use]+.035,
                tint[use], cap_top=False)
        for pos, foot, take in ((left, l0, left_use), (right_leg, r0, right_use)):
            self.shafts(pos[take], t[take], foot[take], h[take]+.02,
                        np.full(int(take.sum()), 1.54), tint[take], take[take])
            sign = 1. if pos is left else -1.
            self.knees(pos[take], t[take], sign, h[take], tint[take])
        self.portals += int(use.sum())

    def knees(self, pos, t, sign, top, tint):
        # Rolled steel haunch and a pair of stiffener plates, kept outside the
        # reserved strip even where the beam itself stops above the pavement.
        mesh = self.mesh
        x = right(t)*sign
        a = pos+x*.73
        b = pos+x*1.32
        for facing in (-1., 1.):
            side = t*.51*facing
            mesh.quads(xyz(a+side, top-.84), xyz(b+side, top-.19),
                       xyz(b+side, top+.04), xyz(a+side, top+.04), tint*1.09,
                       CONCRETE, xyz(t*facing))
        mesh.quads(xyz(a-t*.51, top-.84), xyz(b-t*.51, top-.19),
                   xyz(b+t*.51, top-.19), xyz(a+t*.51, top-.84), tint*.8,
                   CONCRETE, -UP)
        for z, factor in ((.36, 1.18), (1.54, .82)):
            radius = x*.849
            mesh.boxes(pos-radius, pos+radius, 1.31, top-z-.126, top-z,
                       tint*factor, cap_top=False, cap_bottom=False)

    def draw(self, decks):
        c = self.c
        s = np.arange(18.25, c.period, 36.5)
        k = np.searchsorted(c.s, s)
        keep = c.kind[k] == 'deck'
        s = s[keep]
        self.place('main', c.position(s), c.sample(s, c.dir), c.sample(s, c.y),
                   c.sample(s, c.half)*2., 1., main=True)
        for d in decks:
            if d.type in ('canal', 'cross'):
                continue
            spacing = 35. if d.type == 'rail' else 38. if d.type == 'inner' else 42.
            if d.s[-1] < 23.:
                continue
            n = max(1, round(d.s[-1]/spacing))
            at = d.s[-1]*(np.arange(n)+.5)/n
            p, t, y, w = d.at(at)
            if d.type == 'rail' and w[0] > 25.:
                for sign in (-1., 1.):
                    q = p+sign*right(t)*(.26*w)[:, None]
                    self.place(d.name+str(sign), q, t, y, w*.5, d.depth)
            else:
                self.place(d.name, p, t, y, w, d.depth)
        return {'plain': self.total, 'portals': self.portals, 'groups': self.tally}
