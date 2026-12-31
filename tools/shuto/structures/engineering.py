"""Original girder, pier, parapet, rail and bridge details for the Tokyo C1 view."""
import math

import numpy as np
from circuit import right, unit
from details import bridge_treatment, edge_furniture
from mesh import ASPHALT, CONCRETE, PAINT, PAVING, STONE, UP, xyz

STEEL = np.array([
    [.31, .45, .447], [.345, .465, .487], [.379, .499, .453], [.385, .48, .49],
    [.333, .413, .463], [.438, .53, .49], [.434, .485, .5], [.364, .49, .487]])
SLAB = np.array([.599, .587, .544])


def lane_count(deck):
    """Choose a consistent stripe count even where the road tapers to a nose."""
    width = float(np.max(deck.w))
    if deck.type == 'branch':
        return 1 if width < 7.1 else 2 if width < 11.8 else 4
    if deck.type == 'inner':
        return 2
    return int(np.clip(np.rint((width-2.1)/3.4), 1, 6))


def span_uv(deck, x, x1, road=False):
    """Station and transverse metres, with a separate 32 m UV band per lane count."""
    if road:
        lanes = lane_count(deck)
        extent = lanes*1.7+.78
        x, x1 = lanes*32.-extent, lanes*32.+extent
    lo, hi = (np.column_stack((deck.s, np.broadcast_to(value, deck.s.shape)))
              for value in (x, x1))
    return np.stack((lo[:-1], lo[1:], hi[1:], hi[:-1]), axis=1)


def sweep(mesh, deck, c, index):
    q, w, y = deck.xy, deck.w, deck.y
    n = len(y)
    size = w*.5
    distance, k = c.tree.query(q)
    style = deck.type
    metal = STEEL[index % len(STEEL)].copy()
    if style == 'cross':
        metal = np.array([.311, .452, .399]) if index % 3 else np.array([.54, .395, .325])
    if style == 'canal':
        metal = np.array([.493, .471, .42])
    if style in ('rail', 'walk'):
        metal = np.array([.258, .344, .371])
    drives = style in ('branch', 'inner', 'canal', 'cross')
    depth = {'cross': .74, 'walk': .86, 'rail': 1.25, 'canal': .84}.get(style, 1.04)
    deck.depth = depth
    outer = np.full(n, 1.03)
    if style in ('cross', 'canal'):
        outer[:] = .69
    if style == 'rail':
        outer[:] = .64
    t = deck.cross
    side = xyz(unit(t[1:]+t[:-1]))
    lip = np.minimum(.34, .195*size)
    edge = np.minimum(.47, .23*size)
    near = np.minimum(distance[:-1], distance[1:]) < 65.
    mesh.section('deck '+style)

    def profile(x, dz):
        return xyz(q+t*np.broadcast_to(x, (n,))[:, None], y+dz)

    def band(x, z, x1, z1, colour, norm, material=CONCRETE, active=None):
        a, b = profile(x, z), profile(x1, z1)
        sel = slice(None) if active is None else active
        if np.ndim(norm) == 2:
            norm = norm[sel]
        # Use distance along the sweep rather than a projection about the world
        # origin. The latter jumps at every bend of a curved steel web.
        if material == ASPHALT:
            uv = span_uv(deck, x, x1, road=True)[sel]
        elif np.ndim(norm) == 2:
            uv = span_uv(deck, z, z1)[sel]
        else:
            uv = span_uv(deck, x, x1)[sel] if norm[1] < -.75 else None
        mesh.quads(a[:-1][sel], a[1:][sel], b[1:][sel], b[:-1][sel], colour, material, norm, uv)

    if deck.railway == 'monorail':
        # Tokyo Monorail uses two exposed straddle beams with power rails on
        # the webs. Leave daylight around the narrow central rescue walkway.
        deck.depth = 1.38
        mesh.section('monorail')
        for centre in (-1.845, 1.845):
            band(centre-.452, 0., centre+.452, 0., SLAB, UP)
            band(centre-.452, -1.38, centre+.452, -1.38, SLAB*.69, -UP)
            for sign in (-1., 1.):
                x = centre+sign*.452
                band(x, -1.38, x, 0., SLAB*.89, side*sign)
                for h in (-.34, -.94):
                    band(x+sign*.045, h-.12, x+sign*.045, h, metal*.78, side*sign)
        band(-.43, -.84, .43, -.84, metal, UP)
        band(-.43, -1.07, .43, -1.07, metal*.86, -UP)
        for sign in (-1., 1.):
            band(sign*.43, -1.07, sign*.43, -.84, metal, side*sign)
        s = np.arange(8., deck.s[-1]-3., 16.)
        p, direction, h, _ = deck.at(s)
        r = right(direction)
        mesh.boxes(p-r*2.25, p+r*2.25, .37, h-1.38, h-1.05, metal, ends=False)
        return

    material = ASPHALT if drives else PAVING
    asphalt = [.273, .292, .302] if drives else [.417, .441, .427]
    band(-size, 0., size, 0., asphalt, UP, material)
    band(-size+edge, -depth, size-edge, -depth, metal*.865, -UP)
    for sign in (-1., 1.):
        x = sign*size
        beam_x = sign*(size-edge)
        band(beam_x, -depth, beam_x, -.28, metal, side*sign)
        band(beam_x, -.28, x, -.23, SLAB*.845, -UP)
        band(x, -.23, x, outer, SLAB*.965, side*sign)
        band(x, outer, sign*(size-lip), outer+.025, SLAB*1.16, UP)
        band(sign*(size-lip), outer+.025, sign*(size-lip), .0, SLAB*.88, -side*sign)
        if style in ('cross', 'walk', 'canal'):
            # Thin metal handrail with air between the coping and upper tube.
            a = profile(sign*(size-.13), outer+.40)
            b = profile(sign*(size-.13), outer+.51)
            mesh.quads(a[:-1], a[1:], b[1:], b[:-1], metal, CONCRETE, side*sign)
        if style in ('branch', 'inner'):
            # Painted lower flange visible from beside tall or stepped viaducts.
            visible = near & (y[:-1]-c.y[k[:-1]] > 1.25)
            band(beam_x, -.35, beam_x+sign*.035, -.46, metal*1.31,
                 sign*side, CONCRETE, visible)

    for j, direction in ((0, -1.), (-1, 1.)):
        a, b = q[j]-t[j]*size[j], q[j]+t[j]*size[j]
        mesh.quads(xyz(a, y[j]-depth), xyz(b, y[j]-depth), xyz(b, y[j]), xyz(a, y[j]),
                   metal, CONCRETE, xyz(deck.tangent[j]*direction))

    mesh.section('beam details')
    over = (distance < size+11.) & (y-c.y[k] > 6.)
    visible = over[1:] | over[:-1]
    if np.any(visible):
        for sign in (-1., 1.):
            x = sign*size*.41
            band(x-.12, -depth-.19, x+.12, -depth-.19, metal*.97, -UP, CONCRETE, visible)
            for delta in (-1., 1.):
                band(x+delta*.12, -depth-.19, x+delta*.12, -depth, metal*.76,
                     side*delta, CONCRETE, visible)
        if style != 'cross':
            active = np.flatnonzero(over)
            active = active[::max(1, round(16./np.mean(np.diff(deck.s))))]
            at = q[active]
            rim = t[active]*(size[active]-.53)[:, None]
            mesh.boxes(at-rim, at+rim, .31, y[active]-depth-.20, y[active]-depth+.04,
                       metal*.88, cap_top=False, ends=False)
    if style in ('branch', 'inner'):
        edge_furniture(mesh, deck, c, metal)
    if style == 'cross':
        bridge_treatment(mesh, deck, c, metal)
    if style in ('cross', 'walk', 'canal'):
        railings(mesh, deck, metal)
        if style != 'walk':
            abutments(mesh, deck)
    if deck.railway == 'yurikamome':
        # Rubber-tyred guideway with side guide rails and an inspection path.
        for sign in (-1., 1.):
            for x in (1.33, 2.91):
                band(sign*(x-.29), .045, sign*(x+.29), .045, SLAB*.85, UP, PAVING)
            for x in (.49, 3.94):
                band(sign*(x-.07), .42, sign*(x+.07), .42, metal*1.23, UP)
                band(sign*x, .095, sign*x, .42, metal, side*sign)
        band(-.45, .24, .45, .24, SLAB, UP)
    elif deck.railway == 'jr':
        rail_tracks(mesh, deck, metal)


def railings(mesh, deck, metal):
    mesh.section('bridge railings')
    s = np.linspace(.12, deck.s[-1]-.12, math.ceil(deck.s[-1]/3.35)+1)
    p, t, h, w = deck.at(s)
    r = right(t)
    base = h+(.67 if deck.type != 'walk' else 1.)
    for side in (-1., 1.):
        q = p+side*r*(w*.5-.13)[:, None]
        # The Tokyo shader draws both faces of thin sheets in one pass.
        f = q+side*r*.06
        mesh.quads(xyz(f-t*.069, base), xyz(f+t*.069, base),
                   xyz(f+t*.069, base+.52), xyz(f-t*.069, base+.52),
                   metal, CONCRETE, xyz(side*r))
        # Black/yellow caution tiles below the fascia of low urban spans.
        if deck.type == 'cross' and side > 0:
            active = (np.arange(len(q)) % 2 == 1)
            pts = q[active]+side*r[active]*.17
            offset = t[active]*.53
            top = h[active]+.2
            for u in (-.24, .22):
                a = pts+t[active]*u-.20*offset
                b = a+.45*offset
                mesh.quads(xyz(a, top-.3), xyz(b, top-.3), xyz(b+.3*offset, top),
                           xyz(a+.3*offset, top), [.814, .625, .229], PAINT, xyz(side*r[active]))


def abutments(mesh, deck):
    mesh.section('abutments')
    # Retaining faces at both street approaches. The thin bearing layer is
    # inset behind the concrete lip, against the leading edge of the girder.
    for j, away in ((0, -1.), (-1, 1.)):
        t = deck.tangent[j]
        r = right(t)
        anchor = deck.xy[j]-away*t*.72
        span = r*(deck.w[j]*.5-.28)
        top = deck.y[j]-deck.depth
        mesh.boxes(anchor-span, anchor+span, 1.46, top-4.85, top+.06,
                   [.485, .478, .443], STONE, cap_top=False, cap_bottom=False)
        mesh.boxes(anchor-span, anchor+span, 1.74, top-.58, top-.19,
                   [.638, .619, .549], CONCRETE, cap_bottom=False)
        if deck.type == 'cross':
            # Short returns with a dark gap for the corner bearings.
            for sign in (-1, 1):
                a = anchor+sign*span
                b = a-away*t*4.6
                mesh.boxes(a, b, .57, top-4.85, top-.3,
                           SLAB*.84, STONE, cap_top=False, cap_bottom=False)


def rail_tracks(mesh, deck, metal):
    mesh.section('railway')
    n = deck.tracks
    q, y, w = deck.xy, deck.y, deck.w
    pitch = (w-1.)/n
    for j in range(n):
        for gauge in (-.72, .72):
            p = q+deck.cross*((j-(n-1)*.5)*pitch+gauge)[:, None]
            a, b = p-deck.cross*.093, p+deck.cross*.093
            top = y+.14
            mesh.quads(xyz(a[:-1], top[:-1]), xyz(b[:-1], top[:-1]),
                       xyz(b[1:], top[1:]), xyz(a[1:], top[1:]), [.274, .298, .296])
    s = np.arange(11., deck.s[-1]-1., 37.)
    p, t, h, w = deck.at(s)
    r = right(t)
    if n > 2:
        # Catenary gantries along the conventional and high-speed rail corridors.
        for sign in (-1, 1):
            f = p+sign*r*(.5*w-.38)[:, None]
            mesh.boxes(f-t*.13, f+t*.13, .26, h, h+5.95, metal,
                       cap_top=False, cap_bottom=False)
        mesh.boxes(p-r*(.5*w)[:, None], p+r*(.5*w)[:, None], .32, h+5.55, h+5.95, metal)
        # Contact wires in the two urban rail corridors. A small sag per
        # interval breaks up the long sky silhouette of the cross-beams.
        at = np.linspace(s[0], s[-1], len(s)*2-1)
        points, tangent, level, width = deck.at(at)
        y_wire = level+5.49-(np.arange(len(at)) % 2)*.16
        axis = right(tangent)
        for j in range(n):
            x = (j-(n-1)*.5)*(width-1.)/n
            pos = points+axis*x[:, None]
            a, b = xyz(pos, y_wire-.066), xyz(pos, y_wire)
            mesh.quads(a[:-1], a[1:], b[1:], b[:-1], metal*.68,
                       CONCRETE, xyz(axis[:-1]))
