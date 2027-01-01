"""Original short-canopy sightseeing bus for Salisbury Road. All dimensions in metres."""
from math import cos, sin, pi

from mesh import Surface

PAINT, RUBBER, GLASS, TYRE, ALLOY, MATRIX, SEAT, MARKER, LOUVRE, DOOR, LENS = range(11)
SHELL = "eee0bd"
SCARLET = "b72b29"
OXIDE = "791e26"
COPPER = "d9a14d"
INK = "17202b"
PANE = "253b4c"
GUN = "56616a"
NICKEL = "b5b9b7"
AXLES = (-3.6, 2., 3.5)


def box(s, x0, x1, y0, y1, z0, z1, paint, slot=PAINT, foot=.82):
    """Small, solid trim. The lower body and its glass use curved sections."""
    ring = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
    for (x,z), (u,v) in zip(ring, ring[1:] + ring[:1]):
        s.quad([(x,y0,z), (u,y0,v), (u,y1,v), (x,y1,z)], paint, slot, bottom=foot)
    s.quad([(x,y1,z) for x,z in ring], paint, slot)
    s.quad([(x,y0,z) for x,z in reversed(ring)], paint, slot)


def side(s, sx, start, end, bottom, top, paint, slot=PAINT, shade=.90):
    points = [(sx,bottom,start), (sx,bottom,end), (sx,top,end), (sx,top,start)]
    if sx < 0:
        points = [points[i] for i in (1,0,3,2)]
    s.quad(points, paint, slot, bottom=shade)


def wheel(s, sign, z):
    # The cutout in the skirt is open. Model the dark trunk and the rim
    # as separate rolled sections, including the rear axle's recessed dish.
    seg = 20

    def ring(radius, width):
        return [(sign*width, .505-radius*cos(i*2*pi/seg), z+radius*sin(i*2*pi/seg)) for i in range(seg)]

    def join(inner, outer, colour, slot):
        for i in range(seg):
            j = (i+1) % seg
            s.quad([inner[i],inner[j],outer[j],outer[i]], colour, slot)

    dish = 1.214 if z < 0 else 1.131
    rim = ring(.477, .845)
    for r, x, colour, slot in ((.505,.885,"151b20",TYRE), (.505,1.132,"1b2027",TYRE),
             (.477,1.186,"2a2e32",TYRE), (.373,1.204,"353b40",TYRE), (.311,1.192,"252a2e",TYRE),
             (.308,1.209,NICKEL,ALLOY), (.263,1.205,"7e8990",ALLOY), (.225,dish,"48525c",ALLOY),
             (.132,dish+.016,"afb5b5",ALLOY), (.105,1.246,"47545b",ALLOY)):
        edge = ring(r, x)
        join(rim, edge, colour, slot)
        rim = edge
    c = (sign*1.25,.505,z)
    s.triangles([(p, q, c) for p,q in zip(rim, rim[1:]+rim[:1])], NICKEL, ALLOY)
    for i in range(8):
        angle = i*pi/4
        centre = (sign*(dish+.015),.505+.194*cos(angle),z+.194*sin(angle))
        x, y, w = centre
        s.quad([(x,y+.033*cos(k+angle),w+.033*sin(k+angle))
                for k in (0, .5*pi, pi, 1.5*pi)], "36414b", RUBBER)
    # The lip of the wheel house and a dark liner behind the tyre.
    def arch(r, x):
        return [(sign*x, .505+r*sin(k*pi/12), z-r*cos(k*pi/12)) for k in range(13)]
    inner = arch(.575,1.263)
    outer = arch(.631,1.273)
    well = arch(.575,.79)
    for a,b,d,h,k,l in zip(inner,inner[1:],outer,outer[1:],well,well[1:]):
        s.quad([a,b,h,d], OXIDE, PAINT)
        s.quad([a,b,l,k], INK, RUBBER)
        s.quad([d,h,(h[0],1.20,h[2]),(d[0],1.20,d[2])], SHELL, PAINT, bottom=.76)
    for offset in (-.603,.603):
        side(s,1.266*sign,z+offset-.028,z+offset+.028,.205,.505,OXIDE)


def flank(s, sign):
    for axle in AXLES:
        wheel(s, sign, axle)
    for a,b in zip([-5.61]+[z+.631 for z in AXLES], [z-.631 for z in AXLES]+[5.61]):
        side(s,sign*1.262,a,b,.205,.44, SCARLET, shade=.62)
        side(s,sign*1.262,a,b,.44,.493, COPPER)
        side(s,sign*1.262,a,b,.493,1.2, SHELL)
        side(s,sign*.794,a,b,.13,.21, INK, RUBBER)
    side(s,sign*.78,-5.61,5.61,.18,1.235,"10151a",RUBBER)
    # Two rows with independent pitch. A compound break above the wheel
    # arch keeps the lower glazing inside the sill, with a bright drip rail.
    side(s,1.249*sign,-5.61,5.61,1.20,2.28,INK,RUBBER)
    side(s,1.266*sign,-5.61,5.61,2.28,2.44,SHELL)
    side(s,1.269*sign,-5.61,5.61,2.44,2.53,COPPER)
    side(s,1.271*sign,-5.61,5.61,2.53,3.18,SCARLET,shade=.77)
    side(s,1.264*sign,-5.61,5.61,3.18,3.24,OXIDE)
    side(s,1.262*sign,-5.61,5.61,3.24,3.27,NICKEL,ALLOY)
    side(s,1.203*sign,-5.61,5.61,2.48,3.27,INK,RUBBER)
    side(s,1.253*sign,-5.61,-1.86,3.27,4.29,INK,RUBBER)
    for a,b in ((-5.61,-4.08),(-4.08,-2.83),(-2.83,-1.86)):
        side(s,sign*1.263,a+.055,b-.055,3.31,4.23,"435965",GLASS)
    for a,b in zip((-5.6,-4.12,-2.65,-1.2,.2,1.71,3.13,4.59), (-4.12,-2.65,-1.2,.2,1.71,3.13,4.59,5.61)):
        if sign < 0 and a in (-5.6,-1.2):
            for offset in (a, (a+b)/2):
                end = offset+(b-a)/2
                side(s,-1.268,offset+.003,end-.003,.207,2.276,INK,RUBBER)
                for lo,hi in ((.304,1.114),(1.195,2.176)):
                    side(s,-1.275,offset+.063,end-.063,lo,hi,PANE,DOOR)
                side(s,-1.275,offset+.063,end-.063,1.114,1.195,COPPER,ALLOY)
        elif a==4.59:
            side(s,sign*1.262,a,b,1.20,2.27,SHELL)
            side(s,sign*1.272,a+.105,b-.09,1.41,2.04,GUN,LOUVRE)
        else:
            side(s,sign*1.258,a+.043,b-.043,1.246,2.21,PANE,GLASS,shade=.80)
            if a not in (-5.6,3.13):
                side(s,sign*1.267,a+.043,b-.043,1.965,1.991,GUN,ALLOY)
    # Forward stripe rises across the launch, then trails off over the drive axles.
    wave = [(-5.61,2.55),(-4.,2.55),(-2.8,2.62),(-1.65,2.81),(-.1,2.99),
            (1.1,3.01),(2.45,2.94),(4.49,2.69),(5.61,2.62)]
    for (z0,y0),(z1,y1) in zip(wave, wave[1:]):
        for dy,colour,thick in ((0,SHELL,.078),(.099,COPPER,.033)):
            s.quad([(sign*1.275,y0+dy,z0),(sign*1.275,y1+dy,z1),
                    (sign*1.275,y1+dy+thick,z1),(sign*1.275,y0+dy+thick,z0)],colour)
    for z in (-4.46, -.93, 1.10, 4.61):
        side(s,sign*1.274,z-.065,z+.065,.315,.37,"ee8a21",MARKER)
    # Rail rises above the rear parapet. Keep glimpses of sky beneath it.
    for z in (-1.78,.17,2.04,3.85,5.52):
        box(s,1.217*sign-.018,1.217*sign+.018,3.25,3.50,z-.022,z+.022,GUN,ALLOY)
    box(s,1.217*sign-.025,1.217*sign+.025,3.475,3.515,-1.86,5.57,NICKEL,ALLOY)


def destination(s, z, baseline, text):
    """Small amber matrix, read from outside the vehicle on each end."""
    right = -1 if z < 0 else 1
    script = {
        "H": (5,5,7,5,5), "K": (5,5,6,5,5), "1": (2,6,2,2,7), " ": (0,)*5,
        "P": (6,5,6,4,4), "I": (7,2,2,2,7), "E": (7,4,7,4,7), "R": (6,5,6,5,5),
    }
    pitch = .051
    for i, ch in enumerate(text):
        for j,row in enumerate(script[ch]):
            y = baseline + (4-j)*pitch
            for bit in range(3):
                if (4 >> bit) & row:
                    centre = (4*i+bit-(len(text)*4-2)/2)*pitch
                    l,r = right*(centre-.455*pitch),right*(centre+.455*pitch)
                    s.quad([(l,y,z), (r,y,z), (r,y+.044,z), (l,y+.044,z)], "ffae39", MATRIX)


def ends(s, direction):
    # Raised shoulder corners ground the broad windscreen. Transition to
    # flat sides on a quarter ellipse, with softer corners above the dash.
    def outline(width, length, height):
        v = [(x*width, height, direction*(length-.036*x*x)) for x in (-.831,-.57,-.28,0,.28,.57,.831)]
        for step in (1,2,3,4):
            theta = step*pi/8
            x = width*(.831+.169*sin(theta))
            z = 5.61+(length-.025-5.61)*cos(theta)
            v = [(-x,height,direction*z)] + v + [(x,height,direction*z)]
        return v
    front = direction == -1
    ring = outline(1.242,5.856,.204)
    rows = [(.42,5.968,1.262,SCARLET,PAINT),(.49,5.982,1.261,COPPER,ALLOY),
            (.838,5.966,1.261,SHELL,PAINT),(1.067,5.992,1.267,SHELL,PAINT),
            (1.132,5.986,1.265,INK,RUBBER),(1.27,5.974,1.259,INK,RUBBER),
            (2.222,5.944,1.252,PANE,GLASS), (2.288,5.94,1.255,INK,RUBBER),
            (2.549,5.934,1.266,SHELL,PAINT), (3.189,5.898,1.271,SCARLET,PAINT),
            (3.27,5.878,1.262,OXIDE,PAINT)]
    if front:
        rows += [(3.338,5.881,1.26,INK,RUBBER), (4.195,5.727,1.245,"445765",GLASS),
                 (4.256,5.728,1.248,INK,RUBBER), (4.326,5.741,1.252,SCARLET,PAINT),
                 (4.388,5.694,1.170,"da5241",PAINT)]
    for y,z,w,paint,slot in rows:
        band = outline(w,z,y)
        for i in range(len(band)-1):
            points = [ring[i],ring[i+1],band[i+1],band[i]]
            tint, code = paint,slot
            if slot==GLASS:
                if i in (1,12):
                    tint,code=INK,RUBBER
                if not front:
                    tint,code=SCARLET,PAINT
            if direction>0:
                points = [points[i] for i in (1,0,3,2)]
            s.quad(points,tint,code,bottom=.8)
        ring = band
    # Flat LED case sits proud of the windscreen brow.
    z = direction*5.965
    box(s,-.915,.915,2.534,3.013,z-.015,z+.015,"151921",RUBBER)
    destination(s, direction*5.987,2.644,"HK1 PIER" if front else "HK1")
    for k in (-1,1):
        if front:
            # The lamps follow the corner sweep. Two optical cells under
            # the same visor, with the amber marker fitted outboard.
            eye = [(.618,.594,5.983), (1.112,.649,5.924), (1.14,.88,5.917), (.763,.769,5.975)]
            s.quad([(k*x,y,-z) for x,y,z in eye],INK,RUBBER)
            for centre,colour,slot in ((.81,"eee5ce",LENS),(.979,"bad9e9",LENS),(1.08,"f69a30",MARKER)):
                y = .664+.23*(centre-.76)
                w = .046 if slot==MARKER else .061
                s.quad([(k*(centre+dx),y+dy,-(5.994-(centre+dx-.61)*.114))
                        for dx,dy in [(-w,-.037),(w,-.037),(w,.037),(-w,.037)]],colour,slot)
            # Short arms keep the mirrors inside the 2.55 m width allowance.
            x = 1.207*k
            box(s,x-.038,x+.038,1.741,2.314,-5.94,-5.88,"252d37",RUBBER)
            box(s,x-.063,x+.063,1.719,2.03,-5.992,-5.87,SCARLET)
        else:
            x = k*1.039
            box(s,x-.069,x+.069,.378,1.107,5.934,5.985,INK,RUBBER)
            for j,colour in enumerate(("be2727","f6d696","ff862b","e02925")):
                y = .426+j*.157
                box(s,x-.048,x+.048,y,y+.116,5.983,5.991,colour,MARKER)
    if front:
        box(s,-.511,.511,.581,.813,-5.986,-5.957,GUN,LOUVRE)
        box(s,-.243,.243,.328,.466,-5.999,-5.971,"f3ebcc",PAINT)
        for start in (-.8,.11):
            s.quad([(start,1.257,-5.994),(start+.68,1.368,-5.993),
                    (start+.68,1.391,-5.993),(start,1.28,-5.994)],INK,RUBBER)
    else:
        box(s,-.861,.861,.703,1.153,5.967,5.996,INK,LOUVRE)
        box(s,-.24,.24,.35,.491,5.967,5.999,"e8b542",PAINT)
        box(s,-.88,.88,1.26,2.206,5.93,5.991,SHELL)
        for k in range(3):
            box(s,-.58,.58,1.554+k*.115,1.602+k*.115,5.99,5.998,OXIDE)


def deck(s):
    box(s,-1.249,1.249,2.381,2.579,-5.621,5.634,"3e4245",RUBBER)
    box(s,-1.246,1.246,4.275,4.384,-5.66,-1.86,SCARLET,PAINT)
    box(s,-1.185,1.185,4.384,4.399,-5.641,-1.921,SHELL)
    box(s,-1.245,1.245,4.168,4.254,-1.934,-1.862,NICKEL,ALLOY)
    box(s,-1.191,1.191,3.478,3.516,5.528,5.572,GUN,ALLOY)
    # Ten rows with a central aisle and sculpted shells. Leave the
    # near-side rear stair open. Keep seat backs visible from the pavement.
    for j in range(10):
        z = -3.58 + .948*j
        for x in (-.927,-.47,.47,.927):
            if x<0 and j>=8:
                continue
            colour = "a05c38" if j in (0,3,7) else "315c63"
            def back(w, y, dz):
                return [(x-w,y,z+dz),(x+w,y,z+dz)]
            edge = [back(.204,2.797,-.388),back(.209,2.902,-.368),back(.206,2.967,-.055),
                    back(.196,3.384,.018),back(.148,3.536,.047),back(.15,3.54,.134),
                    back(.213,3.394,.129),back(.218,2.805,.043)]
            for i,(a,b) in enumerate(zip(edge,edge[1:])):
                s.quad([*a,*reversed(b)],SHELL if i==4 else colour, SEAT, bottom=.83)
            for k in (0,1):
                s.quad([edge[i][k] for i in (2,3,6,7)],"242f36",SEAT)
                s.quad([edge[i][k] for i in (3,4,5,6)],colour,SEAT)
                s.quad([edge[i][k] for i in (0,1,2,7)],"22313c",SEAT)
    box(s,-1.098,-.249,2.58,3.242,3.303,5.506,GUN,RUBBER)


def build():
    model = Surface()
    for sign in (-1,1):
        flank(model,sign)
        ends(model,sign)
    deck(model)
    return model.arrays()
