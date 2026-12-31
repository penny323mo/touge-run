"""Visible roadside furniture and architectural faces of the cross streets."""
import numpy as np
from circuit import right, unit
from mesh import CONCRETE, PAINT, UP, xyz

LIMESTONE = np.array([.673, .651, .586])
STONEWORK = np.array([.516, .538, .511])
GALVANISED = np.array([.59, .628, .604])
WHITE = np.array([.892, .876, .809])
AMBER = np.array([.961, .664, .117])
RED = np.array([.836, .212, .114])


def panel(mesh, a, b, bottom, top, tint, n, material=CONCRETE, uv=None):
    mesh.quads(xyz(a, bottom), xyz(b, bottom), xyz(b, top), xyz(a, top),
               tint, material, xyz(n), uv)


def merge_posts(mesh, deck, c):
    """Orange and white delineators on closed ramp noses, outside both lanes."""
    s = np.arange(3., deck.s[-1]-2., 7.4)
    s = s[np.minimum(s, deck.s[-1]-s) < 55.]
    if not len(s):
        return
    p, tangent, h, width = deck.at(s)
    normal = right(tangent)
    mesh.section('merge delineators')
    for sign in (-1., 1.):
        point = p+sign*normal*np.minimum(width*.5-.165, width*.465)[:, None]
        _, x, k = c.project(point)
        gap = abs(x)-c.half[k]
        visible = ((abs(h-c.y[k]) < 1.65) & (c.kind[k] == 'deck') &
                   (gap > 1.35) & (gap < 5.1))
        q, base = point[visible], h[visible]+1.029
        t, r = tangent[visible], normal[visible]
        for direction, front in ((t, r), (r, t)):
            a, b = q-direction*.068, q+direction*.068
            for y0, y1, colour in ((0., .271, RED), (.271, .391, WHITE), (.391, .55, RED)):
                panel(mesh, a, b, base+y0, base+y1, colour, front, PAINT)


def approach_wings(mesh, c):
    """Street-facing wing walls between the two consecutive Kyobashi bridges."""
    # In the central cut the bare-earth height alternates rapidly between
    # the street surface and the cutting floor. Tie a second, recessed
    # shoulder to the two actual street decks, leaving the main wall intact.
    chain = np.linspace(10396., 10556., 61)
    floor = c.sample(chain, c.y)
    knots = [10396., 10410., 10428., 10443., 10474., 10526., 10544., 10556.]
    crest = np.interp(chain, knots, [-.37, .75, 1.58, 1.56, 4.93, 4.95, 2.71, 1.1])
    mesh.section('Kyobashi wings')
    for sign in (-1., 1.):
        axis = c.sample(chain, c.right)*sign
        a = c.position(chain)+axis*(c.sample(chain, c.half)+1.22)[:, None]
        b = a+axis*.42
        low, top = xyz(a, floor), xyz(a, crest)
        outer = xyz(b, crest)
        normal = xyz(-unit(axis[:-1]+axis[1:]))
        mesh.quads(low[:-1], low[1:], top[1:], top[:-1], STONEWORK, CONCRETE, normal)
        mesh.quads(top[:-1], top[1:], outer[1:], outer[:-1], LIMESTONE, CONCRETE, UP)
        lip = a-.054*axis
        toe, head = xyz(lip, crest-.26), xyz(lip, crest+.08)
        mesh.quads(toe[:-1], toe[1:], head[1:], head[:-1], LIMESTONE, CONCRETE, normal)
        # Short steel rail on exposed sections of the maintenance walk.
        exposed = ((chain > 10443.) & (chain < 10474.)) | ((chain > 10406.) & (chain < 10431.))
        run = exposed[1:] & exposed[:-1]
        rail = a+axis*.168
        low, top = xyz(rail, crest+.567), xyz(rail, crest+.681)
        mesh.quads(low[:-1][run], low[1:][run], top[1:][run], top[:-1][run],
                   GALVANISED*.79, CONCRETE, normal[run])
        k = np.flatnonzero(exposed)
        shift = c.sample(chain[k], c.dir)*.056
        panel(mesh, rail[k]-shift, rail[k]+shift, crest[k], crest[k]+.636,
              GALVANISED*.83, -axis[k])


def edge_furniture(mesh, deck, c, metal):
    """A narrow zinc rail, posts and prismatic cats' eyes on nearby side decks."""
    p, y, w = deck.xy, deck.y, deck.w
    dist, idx = c.tree.query(p)
    rise = y-c.y[idx]
    near = (dist < 29.) & (abs(rise) < 4.6) & (c.kind[idx] != 'tunnel')
    toward = (deck.right*(c.xy[idx]-p)).sum(axis=1)
    mesh.section('side rails')
    for sign in (-1., 1.):
        seen = near & (sign*toward > 0.) & (w > 2.1)
        run = seen[1:] & seen[:-1]
        if not run.any():
            continue
        # One sheet per tube, both sides rendered. The clear air gap above
        # concrete is important against the sky and the opposite carriageway.
        edge = p+sign*deck.cross*(w*.5-.112)[:, None]
        a, b = xyz(edge, y+1.224), xyz(edge, y+1.306)
        normal = sign*unit(deck.right[1:]+deck.right[:-1])
        mesh.quads(a[:-1][run], a[1:][run], b[1:][run], b[:-1][run],
                   GALVANISED, CONCRETE, xyz(normal[run]))
        posts = np.flatnonzero(np.r_[run, False] | np.r_[False, run])
        mid = edge[posts]+sign*deck.right[posts]*.037
        shift = deck.tangent[posts]*.067
        panel(mesh, mid-shift, mid+shift, y[posts]+1.022, y[posts]+1.263,
              GALVANISED*.91, sign*deck.right[posts])
        # End-on reflectors, facing approaching headlights. Doubled at a taper.
        ids = posts[(posts % 3 == 1) | (w[posts] < 4.8)]
        a = edge[ids]+sign*deck.right[ids]*.06
        b = a+sign*deck.right[ids]*.143
        panel(mesh, a, b, y[ids]+1.135, y[ids]+1.272,
              [.93, .591, .148] if sign < 0. else RED, deck.tangent[ids], PAINT)

    # Cap the hollow parapet ends. Narrow ramp noses also get a retroreflective
    # impact face with a white rim, without moving the mapped lane boundary.
    for j, face in ((0, -1.), (-1, 1.)):
        if dist[j] > 85.:
            continue
        n = deck.tangent[j]*face
        r = deck.right[j]
        for side in (-1., 1.):
            b = p[j]+r*side*w[j]*.5
            a = b-r*side*min(.34, .0975*w[j])
            panel(mesh, a, b, y[j], y[j]+1.03, LIMESTONE, n)
        if w[j] < 3.75 and near[j]:
            edge = r*w[j]*.46
            centre = p[j]+n*.008
            panel(mesh, centre-edge, centre+edge, y[j]+.02, y[j]+.91, WHITE, n, PAINT)
            a, b = (centre+n*.022+edge*sign*.91 for sign in (-1., 1.))
            panel(mesh, a, b, y[j]+.105, y[j]+.82, AMBER, n, PAINT,
                  stripe_coords(1.84, .715))

    if deck.type == 'branch':
        merge_posts(mesh, deck, c)
        return
    # Closely spaced transverse stiffeners below the double-deck sections.
    # They stay behind the prior low point of the stringers.
    mesh.section('soffit bracing')
    s = np.arange(4.4, deck.s[-1]-.85, 7.7)
    q, tangent, h, width = deck.at(s)
    d, k = c.tree.query(q)
    seen = (d < 11.5) & (h-c.y[k] > 7.05) & (c.kind[k] != 'tunnel')
    q, h = q[seen], h[seen]-deck.depth
    rim = right(tangent[seen])*(width[seen]*.5-.55)[:, None]
    mesh.boxes(q-rim, q+rim, .162, h-.155, h+.014, metal*1.21,
               cap_top=False, ends=False)


def stripe_coords(w, h):
    return np.array([[[0., 0.], [w, 0.], [w, h], [0., h]]])


def bridge_face(c, deck, side):
    """Locate the road under an individual fascia, including the skew at Uneme."""
    st = float(deck.name.split('-')[-1])
    t = deck.tangent[0]
    out = side*deck.right[0]
    mid = deck.xy[0]+out*(deck.w[0]*.5+.04)
    stations = c.s[abs(c.s-st) < 70.]
    delta = (c.position(stations)-mid)@out
    pairs = np.flatnonzero(delta[1:]*delta[:-1] <= 0.)
    if not len(pairs):
        raise ValueError(f'Cross street did not intersect C1 at {deck.name}')
    k = pairs[np.argmin(abs(stations[pairs]-st))]
    s = stations[k]+(stations[k+1]-stations[k])*delta[k]/(delta[k]-delta[k+1])
    p = c.position(s)
    grade = np.interp((p-deck.xy[0])@t, deck.s, deck.y)
    return p, out, s, float(grade), t@c.sample(s, c.right)


def bridge_treatment(mesh, deck, c, metal):
    """Square abutments and piers, or two shallow segmental arches at Uneme."""
    arch = deck.name == '跨線橋-11515'
    t = deck.tangent[0]
    end_faces = []
    for side in (-1., 1.):
        p, n, s, top, dot = bridge_face(c, deck, side)
        floor = c.sample(s, c.y)
        half = c.sample(s, c.half)
        r = t/dot
        # Right post sits in the gap to the counterflow. Preserve one metre
        # beyond the driving half-width at the leading edge of each footing.
        gap = 6.67 if arch else half+1.99
        left_end, right_end = (-gap-2.85, gap+13.25)
        # Keep mouldings on the actual cross street, including on a skew.
        along = (p-deck.xy[0])@t
        left_end = max(left_end, (-along+.35)*dot)
        right_end = min(right_end, (deck.s[-1]-along-.35)*dot)
        a, b = p+r*left_end, p+r*right_end
        mesh.section('bridge cornices')
        # Top edge catches daylight. Underside and the two recesses remain dark.
        for low, high, outset, colour in (
                (.51, .695, .092, LIMESTONE*1.07), (.405, .52, .039, metal*.74),
                (-.21, .425, .019, STONEWORK if arch else LIMESTONE*.94),
                (-.32, -.20, .085, LIMESTONE*1.03), (-.685, -.32, .015, metal)):
            panel(mesh, a+n*outset, b+n*outset, top+low, top+high, colour, n)
        # Railing mullions sit behind the coping, with a thinner bottom rail.
        sweep = np.arange(.14, np.linalg.norm(b-a)-.1, .55 if arch else 1.18)
        posts = a-n*.106+sweep[:, None]*t
        panel(mesh, posts-t*.032, posts+t*.032, top+.65, top+1.18, metal*.81, n)
        panel(mesh, a-n*.107, b-n*.107, top+.729, top+.789, metal*.90, n)
        mesh.section('bridge shoulders')
        supports = []
        for offset, width in ((-gap-.57, 2.12), (gap, 1.03)):
            # The width is measured transversely to C1, the depth along C1.
            # Following the lane tangent keeps a skew pier out of the road.
            centre = p+offset*r
            base = centre-n*.38
            low = floor-1.45
            axis = unit(c.sample(s, c.dir))
            axis *= np.sign(axis@n)
            mesh.boxes(base-axis*.62, base+axis*.62, width, low, top-.37,
                       STONEWORK if arch else LIMESTONE, cap_top=False, cap_bottom=False)
            mesh.boxes(base-axis*.69, base+axis*.69, width+.23, top-1.22, top-.75,
                       LIMESTONE, cap_top=False, cap_bottom=False)
            mesh.boxes(base-axis*.59, base+axis*.59, width+.09, top-.795, top-.59,
                       metal*.68, cap_top=False, cap_bottom=False)
            supports.append(centre)
            if side > 0.:
                # In a cutting the main parapet hides the lower 2.65 metres.
                # Raise the hazard panel to the part of the pier drivers see.
                lift = 1.97 if floor < 4. else 0.
                impact_face(mesh, base+axis*.72, axis, floor+lift, min(width, 1.05))
        if arch:
            mesh.section('Uneme arch')
            arcs = []
            for middle, radius in ((0., gap-.46), (gap+6.3, 5.82)):
                a = arch_face(mesh, p+n*.155, r, n, top, middle, radius)
                arcs.append(a)
        else:
            arcs = []
        end_faces.append((supports, arcs, top, floor))

    (support0, arc0, y0, base0), (support1, arc1, y1, base1) = end_faces
    for a, b in zip(arc0, arc1):
        mesh.quads(a[:-1], a[1:], b[1:], b[:-1], STONEWORK*.75, CONCRETE, -UP)
    # Return walls behind the left thrust block. The centre stays open on
    # ordinary bridges so the neighbouring road is visible between columns.
    mesh.section('bridge returns')
    for j in range(2 if arch else 1):
        a, b = support0[j], support1[j]
        # A long bridge can span a bend, so interpolate the offsets along
        # the cutting. A straight chord here would cross the racing corridor.
        st, x, _ = c.project(np.stack((a, b)))
        u = np.linspace(0., 1., max(3, int(abs(st[1]-st[0])/4.)+1))
        chain = c.position(st[0]+u*(st[1]-st[0]), x[0]+u*(x[1]-x[0]))
        chain[0], chain[-1] = a, b
        mesh.boxes(chain[:-1], chain[1:], 1.28 if j == 0 else .83,
                   min(base0, base1)-1.35, min(y0, y1)-.42,
                   STONEWORK*.91, cap_top=False, cap_bottom=False, ends=False)


def impact_face(mesh, p, n, y, width):
    """Recessed caution panel and two red and white reflective shoe bands."""
    t = right(n)
    a, b = p-t*(width*.50), p+t*(width*.50)
    panel(mesh, a, b, y+.5, y+2.86, WHITE, n, PAINT)
    rim = .074
    a, b = a+t*rim+n*.021, b-t*rim+n*.021
    panel(mesh, a, b, y+1.21, y+2.78, AMBER, n, PAINT,
          stripe_coords(width-2.*rim, 1.57))
    for i in range(2):
        at = y+.58+.31*i
        panel(mesh, a, b, at, at+.17, RED, n, PAINT)


def arch_face(mesh, p, r, n, top, centre, radius):
    # Segmental arch with a steeper transition at the springing. The stone
    # archivolt is deliberately separate from the structural concrete soffit.
    x = np.linspace(-1., 1., 25)
    plan = p+r*(centre+radius*x[:, None])
    # Flatten the traffic arch to leave camera clearance at both shoulders.
    rise = (.546*x**2+.115*x**10+.38*x**34 if centre == 0.
            else 1.18*x**2+.57*x**10)
    base = top-.984-rise
    a, b = xyz(plan, base), xyz(plan, top+.42)
    mesh.quads(a[:-1], a[1:], b[1:], b[:-1], LIMESTONE*.86, CONCRETE, xyz(n))
    ring = plan+n*.045
    inner, outer = xyz(ring, base), xyz(ring, base+.274)
    # Alternating voussoirs and a small trapezoidal keystone at the crown.
    tone = .87+.115*(np.arange(len(x)-1) % 2)
    mesh.quads(inner[:-1], inner[1:], outer[1:], outer[:-1],
               tone[:, None]*STONEWORK, CONCRETE, xyz(n))
    key = p+n*.065+r*centre
    mesh.quads(xyz(key-r*.216, top-1.06), xyz(key+r*.216, top-1.06),
               xyz(key+r*.315, top-.34), xyz(key-r*.315, top-.34),
               LIMESTONE, CONCRETE, xyz(n))
    return a
