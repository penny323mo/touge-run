"""Street-level rooms, displays, sheltered entrances and bilingual corner plates."""
from math import cos, pi, sin

import shapely as sh

from mesh import COOL, GLASS, LIGHT, MATTE, METAL, SIGN, STONE, TILE, VENT, WARM, Wall, tint
from shopfronts import GLAZING, METALS, SIGNS, blade, glyph

# Site identity follows the survey and field guide. Tenancies, display contents
# and exact locations of doors are independent interpretations for this scene.
ENTRIES = {
    "1108247420": ("arcade", "WING ON PLAZA", .37),
    "1108247410": ("hotel", "KOWLOON", .52),
    "1108247381": ("arcade", "TSIM SHA TSUI CENTRE", .40),
    "1108247365": ("arcade", "EMPIRE CENTRE", .58),
    "1910229204": ("hotel", "HARBOUR", .60),
    "1108247313": ("hotel", "MILLENNIUM", .45),
    "1108247293": ("arcade", "PLAZA", .53),
    "1810019230": ("hotel", "SCIENCE", .50),
    "1108247284": ("arcade", "CENTRE", .61),
    "1108247278": ("arcade", "GALLERIA", .46),
    "1108247309": ("hotel", "PARK HOTEL", .47),
    "1108243736": ("plaza", "CAMERON PLAZA", .67),
    "1108247384": ("arcade", "ART MALL", .59),
    "1108247406": ("arcade", "MIRADOR", .41),
    "1108247412": ("arcade", "SQUARE", .51),
    "1108247424": ("hotel", "GOLDEN MILE", .52),
    "1108247433": ("passage", "", .50),
}
TRADES = ("tea", "tailor", "market", "cafe", "time", "gallery", "exchange")
SHOP_NAMES = {
    "tailor": ("三元", "日月洋服", "上品", "小川", "和光布行", "木本", "光生", "日光洋服"),
    "gallery": ("文山", "星月", "山水", "和木", "月光", "一品", "山川", "星光"),
    "tea": ("山茶", "茶心", "一口茶", "星月茶坊", "上品茶", "金山茶行", "三元茶室", "平安茶坊"),
    "market": ("金禾米行", "金川士多", "日光文具", "上品", "一品", "三元"),
    "cafe": ("一品冰室", "小川冰室", "香茶", "小川", "金禾", "天元"),
    "time": ("金星", "日月", "星月", "光生", "星光", "金行"),
    "herbs": ("金禾藥房", "平安藥房", "和光藥房"),
    "exchange": ("金山行", "金行", "平安", "天元", "金星", "大和"),
}
TITLES = {
    "tailor": ("SILK", "TAILOR", "ATELIER"), "time": ("WATCH", "GOLD", "TIME"),
    "tea": ("TEA", "CHA", "TEA HOUSE"), "market": ("MART", "STORE", "DELI"),
    "gallery": ("GALLERY", "ART", "STUDIO"), "exchange": ("CHANGE", "EXCHANGE", "SIM"),
    "cafe": ("CAFE", "DINING", "BAKERY"), "herbs": ("HERBS", "TONICS", "HERBAL"),
}
# A distinct sequence along narrow blocks avoids identical adjoining displays
# and keeps the larger ice room and tailor windows close to the front of the run.
CAMERON = {
    "1108243726": ("tea", "herbs", "exchange", "gallery", "market"),
    "1108243738": ("time", "cafe", "tailor", "gallery"),
    "1108247333": ("tailor", "time", "market", "cafe", "exchange", "gallery"),
    "1108243723": ("market", "time"),
    "1108243727": ("tea", "tailor"),
    "1108243778": ("time", "herbs", "tailor"),
    "1108243788": ("gallery", "exchange", "cafe"),
    "1108247339": ("tea", "market", "time"),
    "1108247331": ("market", "cafe"),
    "1108243736": ("gallery", "cafe", "time", "market", "tailor", "exchange"),
    "1108243750": ("exchange", "herbs", "time", "market"),
    "1108247341": ("tailor", "tea", "gallery"),
}
FLAVOURS = ("d69f47", "cb4934", "a4b883", "58948b", "e8b78a", "6386ad", "dd7651")
FABRICS = ("993334", "deb76e", "397677", "3b5172", "995166", "d9c1a0", "58827f", "d86451")


def strip(w, points, colour, material=MATTE):
    """Panel in the wall's horizontal, vertical, outward coordinate system."""
    w.mesh.quad(tuple(w.point(*q) for q in points), colour, material)


def reveal(w, a, b, y, top, d, color):
    """The inset back, floor, soffit and side returns meet the measured corner piers."""
    w.face(0., a, y, top, 0., color, STONE)
    w.face(b, w.length, y, top, 0., color, STONE)
    w.face(a, b, y, top, -d, "423b36", MATTE, bottom=.48)
    for u, back, front in ((a, 0., -d), (b, -d, 0.)):
        Wall(w.mesh, w.xz(u, back), w.xz(u, front)).face(0., d, y, top, 0., tint(color, .61), STONE)
    strip(w, ((a, y, 0.), (b, y, 0.), (b, y, -d), (a, y, -d)), "a79b8b", TILE)
    strip(w, ((a, top, -d), (b, top, -d), (b, top, 0.), (a, top, 0.)), "685646", METAL)


def column(w, u, r, y, top, d, front, tone, mat):
    """Rear-attached pier without concealed caps under the lintel."""
    w.face(u - r, u + r, y, top, front, tone, mat, bottom=.72)
    for x, p, q in ((u - r, d, front), (u + r, front, d)):
        side = Wall(w.mesh, w.xz(x, p), w.xz(x, q))
        side.face(0., side.length, y, top, 0., tint(tone, .67), mat, bottom=.75)


def doors(w, a, b, y, top, d, frame, interior, double):
    """Angled reveals, stepped doors, pull handles and a backlit transom."""
    r = min(.34, (b - a) * .16)
    mid = (a + b) / 2
    head = min(y + (2.61 if double else 2.31), top - .23)
    for u, v, depth, back in ((a, a + r, -.032, -d), (b - r, b, -d, -.032)):
        plane = Wall(w.mesh, w.xz(u, depth), w.xz(v, back))
        plane.face(0., plane.length, y, top, 0., tint(frame, .74), METAL)
        plane.face(.035, plane.length - .034, y + .18, head - .13, .015, "465460", GLASS)
    w.face(a + r, b - r, y, head, -d, tint(interior, 1.17), GLASS, bottom=.74)
    w.face(a + r, b - r, head, top, -d, tint(interior, 1.46), WARM)
    for x in (a + r, b - r):
        w.face(x - .04, x + .04, y, top, .028 - d, tint(frame, 1.29), METAL)
    w.face(a + r, b - r, y, y + .23, .014 - d, frame, METAL)
    w.face(a + r, b - r, y + 1.025, y + 1.113, .034 - d, "cbbca6" if double else "b0b8b1", METAL)
    w.face(a + r, b - r, head - .08, head + .03, .012 - d, frame, METAL)
    if double:
        w.face(mid - .047, mid + .047, y, head, .022 - d, frame, METAL)
    for x in (mid - .135, mid + .135) if double else (a + r + .18,):
        w.face(x - .027, x + .027, y + .73, y + 1.52, .049 - d, "e3c187", METAL)


def tailor(w, l, r, y, depth, key):
    """Lined jacket forms, silk swatches and dress stands behind the glazing."""
    width = r - l
    count = 3 if width > 4.9 else 2 if width > 1.68 else 1
    if key % 3 == 0 and width > 1.42:
        # The cloth counter has full bolts of varying heights, seen edge on.
        n = 6 if width > 3.2 else 4
        right = l + width * .41
        for j in range(n):
            u, v = l + .03 + (right - l) * j / n, l + (right - l) * (j + 1) / n
            h = y + 1.22 + .115 * ((key + j * 3) % 5)
            w.face(u, v, y, h, depth, FABRICS[(key + j) % len(FABRICS)])
            w.face(u, v, h - .38, h - .29, depth + .018, "ecd9b0", METAL)
        l, width, count = right, r - right, 1
    for j in range(count):
        x = l + width * (j + .5) / count
        h = 1.63 + (key + j) % 3 * .105
        z = depth + .044 * (j % 2)
        colour = FABRICS[(key + j * 3) % len(FABRICS)]
        w.face(x - .044, x + .044, y, y + h + .091, z - .039, "d9b98b")
        w.face(x - .213, x + .213, y, y + .064, z, "94847b", METAL)
        if (key + j) % 3 == 1:
            # Jacket with a white shirt, long vent, pointed lapels and dark tie.
            u = min(.255, width / count * .29)
            w.face(x - u, x + u, y + h - .91, y + h, z, "eae1cf")
            for side in (-1, 1):
                a, b = x + side * u, x + side * .018
                outline = [(a, y + h - .91, z + .024), (b, y + h - .91, z + .052),
                           (b, y + h - .42, z + .052), (a, y + h, z + .024)]
                strip(w, outline if side < 0 else outline[::-1], tint(colour, .72 if side < 0 else .93))
            w.face(x - .033, x + .033, y + h - .46, y + h - .058, z + .064, "632d2c")
            continue
        # The centre crease stands proud of the two side folds.
        strip(w, ((x - .29, y + h - .23, z), (x + .29, y + h - .23, z),
                  (x + .095, y + h, z), (x - .095, y + h, z)), colour)
        strip(w, ((x - .15, y + h - .59, z + .052), (x + .15, y + h - .59, z + .052),
                  (x + .29, y + h - .23, z), (x - .29, y + h - .23, z)), colour)
        skirt = .33 if (key + j) % 3 else .215
        for side in (-1, 1):
            outline = [(x + skirt * side, y + .16, z), (x, y + .16, z + .13),
                       (x, y + h - .59, z + .052), (x + .15 * side, y + h - .59, z + .052)]
            strip(w, outline if side < 0 else outline[::-1], tint(colour, .76 if side < 0 else .96))
        w.face(x - .16, x + .16, y + h - .65, y + h - .58, z + .068, "e4bd71", METAL)


def stock(w, l, r, y, depth, key, trade):
    """Shelved goods, a money changer's rate board, and an open food counter."""
    width = r - l
    mid = (l + r) / 2
    if trade == "exchange":
        w.face(l, r, y + .21, y + 1.94, depth, "192e31", METAL)
        for k in range(4):
            t = y + .39 + k * .38
            w.face(l + .12, l + width * .31, t, t + .17, depth + .032, "d3ca99", SIGN)
            for x in (.46, .75):
                w.face(l + width * x, l + width * (x + .19), t, t + .15, depth + .032,
                       "f1a953" if k % 2 else "7cdaa3", LIGHT)
        w.box(l - .02, r + .02, y + 2., y + 2.31, depth - .01, .016, "b13d29", METAL, top=False)
        w.face(l + .13, r - .13, y + 2.09, y + 2.18, .036, "ffedb9", LIGHT)
    elif trade in ("cafe", "tea"):
        # A stacked timber tea cabinet or pastry case starts on the plinth.
        tea = trade == "tea"
        finish = ("8a5035", "87512d", "71403a") if tea else ("417475", "9b6342", "386259")
        w.box(l, r, y, y + .73, depth, -.012, finish[key % 3], TILE, caps=False)
        w.face(l, r, y + .64, y + .72, .007, "e4cc9f", LIGHT)
        stride = min(1.29, width * .46)
        for j in (-1, 0, 1) if width > 2.2 else (-1, 1):
            x = mid + j * stride * .63
            t = y + 1.94 + ((key + j) % 3) * .13
            w.face(x - .016, x + .016, t + .18, y + 2.54, depth, "44362f", METAL)
            strip(w, ((x - .185, t, depth), (x + .185, t, depth),
                      (x + .085, t + .21, depth), (x - .085, t + .21, depth)),
                  "ffce85" if trade == "cafe" else "fa8252", LIGHT)
        shelf = y + (1.28 if tea else 1.17)
        w.face(l, r, shelf, shelf + .073, .015, "d3ad79", METAL)
        for x in (l + .045, r - .045):
            w.face(x - .042, x + .042, y + .71, shelf, .02, "d3bb92", METAL)
        n = max(3, min(6, round(width / .43)))
        for i in range(n):
            x = l + width * (i + .5) / n
            half = min(.164 if tea else .29, width * .39 / n)
            top = y + (.99 if tea else .847) + .054 * ((key + i) % 3)
            w.face(x - half, x + half, y + .735, top, depth + .031,
                   FLAVOURS[(key + i * 4) % len(FLAVOURS)], TILE)
            if tea:
                w.face(x - half, x + half, top - .013, top + .053, depth + .047, "dbb66e", METAL)
        if not tea:
            w.face(l + .12, r - .12, y + .76, y + .819, depth + .065, "dab99d", METAL)
    elif trade == "herbs":
        w.face(l, r, y, y + 2.28, depth, "714733", TILE)
        for j in range(4):
            h = y + .07 + j * .474
            w.face(l, r, h, h + .087, depth + .089, "bd9153", METAL)
            for k in range(4):
                x = l + width * (k + .5) / 4
                radius = min(.205, width * .102)
                w.face(x - radius, x + radius, h + .087, h + .41, depth + .033,
                       ("c49351", "905243", "abba82", "9d7848")[(j + k + key) % 4], TILE)
                w.face(x - radius, x + radius, h + .397, h + .465, depth + .063, "e1c599", METAL)
        w.face(l, r, y + 2.16, y + 2.24, depth + .056, "f1c280", LIGHT)
    else:
        for j in range(3):
            t = y + .29 + .57 * j
            w.face(l, r, t, t + .09, depth + .02, "e6d4b9", METAL)
            for k in range(4):
                x = l + width * (.033 + .24 * k)
                h = .22 + .06 * ((key + 3 * j + 5 * k) % 4)
                w.face(x, x + width * .195, t + .09, t + .09 + h, depth,
                       FLAVOURS[(key + k * 2 + j * 3) % len(FLAVOURS)])


def exhibit(w, l, r, y, depth, key, trade):
    """Tiered jewellery stands or a brightly coloured abstract print."""
    width = r - l
    mid = (l + r) / 2
    if trade == "time":
        for i in (-1, 0, 1):
            x = mid + i * width * .292
            h = y + 1.12 - .34 * abs(i)
            radius = width * .11
            w.box(x - radius, x + radius, y, h, depth - .12, depth + .08,
                  "aa8e6b" if i else "d7b98b", METAL)
            w.face(x - radius, x + radius, h - .1, h - .036, depth + .103, "ffe0a6", LIGHT)
            strip(w, ((x - .084, h, depth), (x + .084, h, depth),
                      (x + .16, h + .32, depth), (x - .16, h + .32, depth)),
                  "422f2d" if i else "2e393d")
            w.face(x - .068, x + .068, h + .136, h + .22, depth + .021, "fad078", LIGHT)
    else:
        w.face(l + .14, r - .14, y + .25, y + 2.24, depth, "e5d6ae", WARM)
        w.face(l + .23, r - .23, y + .33, y + 2.16, depth + .022, FLAVOURS[(key + 2) % len(FLAVOURS)])
        if key % 4 == 0:
            # Offset rectangles against a terracotta, indigo or saffron ground.
            for j in range(4):
                a = l + .28 + (width - .56) * (j / 4)
                b = a + (width - .56) * .21
                t = y + .49 + .23 * (j % 3)
                w.face(a, b, t, t + .76, depth + .047, FLAVOURS[(key + 3 * j) % len(FLAVOURS)])
            return
        if key % 4 == 1:
            for j in range(3):
                u = l + .26 + j * (width - .53) / 3.
                v = u + (width - .53) / 3.
                strip(w, ((u, y + .39, depth + .048), (v, y + .81, depth + .048),
                          (v, y + 2.09, depth + .048), (u, y + 1.41, depth + .048)),
                      ("dc7f38", "29444e", "c4a67e")[j], METAL)
            return
        # Sun disc behind two steep ridgelines.
        radius = min(.39, width * .18)
        x = mid - .13 * width
        c = w.point(x, y + 1.57, depth + .036)
        rim = [w.point(x + radius * cos(k * pi / 5), y + 1.57 + radius * sin(k * pi / 5), depth + .036)
               for k in range(11)]
        w.mesh.triangles([(c, a, b) for a, b in zip(rim, rim[1:])], "ffdb95", SIGN)
        for k in (0, 1):
            d = depth + .047 + .012 * k
            strip(w, ((l + .21, y + .32, d), (r - .21, y + .32, d),
                      (r - .21, y + 1.81 - 1.1 * k, d), (l + .21, y + .66 + .49 * k, d)),
                  "456570" if k == 0 else "253f4a")


def awning(w, l, r, y, reach, case, ink, striped):
    """Creased fabric awning with a hem and contrasting gores."""
    depth = min(reach - .035, 1.48 if striped else 1.06)
    count = max(5, round((r - l) / .45) | 1) if striped else 1
    for i in range(count):
        u, v = l + (r - l) * i / count, l + (r - l) * (i + 1) / count
        color = case if i % 2 == 0 else "eadab9"
        strip(w, ((u, y, depth), (v, y, depth), (v, y + .51, .09), (u, y + .51, .09)), color)
        w.face(u, v, y - .21, y, depth, color)
    strip(w, ((l, y + .51, .09), (r, y + .51, .09), (r, y, depth), (l, y, depth)), tint(case, .66))
    w.face(l, r, y - .19, y - .15, depth + .018, ink, METAL)


def shop(w, u, v, y, top, depth, reach, key, trade, small, palette, stats):
    """A tenant with an independent door, display window and fascia."""
    mid, width = .5 * (u + v), v - u
    case, ink, edge = palette
    frame = METALS[key % len(METALS)] if small else edge
    glass = GLAZING[(key // 3) % len(GLAZING)]
    height = (2.78 + (key % 5) * .152) if small else (3.37 + (key % 4) * .183)
    transom = min(y + height, top - .65)
    trim = min(reach, .12 + .026 * (key % 7))
    show = min(1.42, width * .37) if small else min(2.8, width * .36)
    # Alternating left- and right-hand doors break the repetitive centre seam.
    if key % 2:
        a, b, l, r = u + .08, u + show, u + show + .07, v - .07
    else:
        l, r, a, b = u + .07, v - show - .07, v - show, v - .08
    if width < 2.72:
        doors(w, u + .06, v - .06, y, transom, depth * .74, frame, glass, True)
        stats["narrow_bays"] += 1
    else:
        doors(w, a, b, y, transom, depth * .72, frame, glass, b - a > 1.76)
        liner = ("8b6a51", "7e664a", "947455")[key % 3] if trade in ("tailor", "tea", "time") else glass
        w.face(l, r, y, transom, .038 - depth, liner, COOL if trade in ("market", "exchange") else WARM,
               bottom=.64)
        w.face(l, r, transom - .17, transom, -.09, ink, LIGHT)
        if width > 3.3 and trade not in ("cafe", "tea", "herbs"):
            w.face(l, r, transom - .54, transom - .46, trim * .56, frame, METAL)
        plinth = .22 if trade in ("tea", "cafe") else .36
        w.box(l, r, y, y + plinth, -depth + .014, trim * .6, frame, STONE, caps=False)
        item_y, d = y + plinth, -depth * (.28 if small else .37)
        if trade == "tailor":
            tailor(w, l, r, item_y, d, key)
        elif trade in ("time", "gallery"):
            exhibit(w, l, r, item_y, d, key, trade)
        else:
            stock(w, l, r, item_y, d, key, trade)
        for x in (l, r):
            w.face(x - .047, x + .047, y, transom, trim * .55, frame, METAL)
        if width > 6.1:
            x = .5 * (l + r)
            w.face(x - .043, x + .043, y, transom, trim * .55, frame, METAL)
        stats["display_" + trade] += 1
    # Each fascia has a different head height, an illuminated lower edge, and a
    # return at both ends. At shallow approach angles these edges carry the colour.
    panel = min(top, transom + (1.1 if small else .91))
    w.box(u, v, transom, panel, -depth, trim, case, METAL, top=False)
    if panel < top - .02:
        w.face(u, v, panel, top, trim - .08, tint(case, .67), METAL)
    w.face(u, v, transom + .031, transom + .115, trim + .015, edge, LIGHT)
    if small and key % 4 != 2:
        names = SHOP_NAMES[trade]
        text = names[(key // 7) % len(names)]
        stretch = 1.
        stats["shop_names"] += 1
    else:
        text = TITLES[trade][(key // 5) % 3]
        stretch = .72
        stats["shop_captions"] += 1
    size = min((panel - transom) * .72, width * .69 / (len(text) * stretch))
    glyph(w, text, mid, (panel + transom) / 2 + .025, size, trim + .045, ink, stretch=stretch, weight=1.17)
    if (trade in ("tea", "cafe") or trade == "market" and key % 3 == 0) and reach > .63 and width > 2.8:
        awning(w, u + .07, v - .07, transom - .48, reach, case, ink, key % 3 == 1)
        stats["fabric_awnings"] += 1
    elif small and reach > .63 and key % 4 != 2:
        d = min(reach - .04, .9 + (key % 5) * .21)
        w.box(u, v, top - .22, top + .04, -.1, d, frame, METAL)
        w.face(u, v, top - .21, top - .133, d + .019, ink, LIGHT)
    stats["shop_bays"] += 1


def vestibule(w, u, v, y, top, depth, reach, kind, title, palette, stats):
    """Flared porte cochère, recessed entrances, side counters and high-level frieze."""
    case, ink, edge = palette
    hotel = kind == "hotel"
    passage = kind == "passage"
    mid, width = (u + v) / 2, v - u
    lintel = top - (1.25 if hotel else 1.08)
    brass = "c5a66f" if hotel or passage else "acb8b8"
    strip_width = min(2.52, width * .25)
    # The inner door is a few metres behind the colonnade. Side planes turn into
    # the opening, so the entrance is legible from either direction of travel.
    back = depth * .91
    doors(w, mid - strip_width, mid + strip_width, y, lintel, back, edge,
          "5c5040" if hotel else "324650", True)
    for a, b in ((u, mid - strip_width), (mid + strip_width, v)):
        w.face(a, b, y, lintel, .02 - depth, "785e44" if hotel else "416572",
               WARM if hotel else COOL, bottom=.46)
        if passage:
            stock(w, a + .26, b - .26, y + .15, -depth * .55, int(a), "exchange")
        else:
            w.box(a + .26, b - .26, y, y + 1.01, .04 - depth, -.45 * depth, case, TILE)
            w.face(a + .26, b - .26, y + .87, y + .95, .019 - .45 * depth, ink, LIGHT)
            for j in range(4):
                t = a + (b - a) * (j + .5) / 4
                w.face(t - .081, t + .081, y + .35, lintel, .12 - depth, brass, METAL)
            # Twin backlit panels of fluted amber or dark blue glass.
            for j in (-1, 1):
                t = .5 * (a + b) + j * (b - a) * .217
                w.face(t - .29, t + .29, y + 1.34, lintel - .49,
                       .139 - depth, "ce9852" if hotel else "74adb2", WARM if hotel else COOL)
        for t in (a + .07, b - .07):
            column(w, t, .11, y, lintel, -depth, .043, brass, METAL)
    w.box(u, v, lintel, top, -depth, .25, case, METAL)
    if passage:
        # The stepped gold Chungking Mansions arch is fitted around this opening
        # by district.showcase(). The open corridor remains visible beneath it.
        stats["passage_entrances"] += 1
        return
    # Layered fascia, chamfered canopy ends and a splayed, luminous soffit.
    out = min(reach - .072, 2.69 if hotel else 2.05)
    span = min(width * .49, 6.54 if hotel else 7.41)
    for k in range(2):
        d = out - k * .27
        rad = span - k * .31
        fres = lintel - .18 - k * .23
        edge_depth = d * .62
        chord = [(mid - rad, .02), (mid - rad, edge_depth), (mid - rad + .63, d),
                 (mid + rad - .63, d), (mid + rad, edge_depth), (mid + rad, .02)]
        for a, b in zip(chord, chord[1:]):
            panel = Wall(w.mesh, w.xz(*a), w.xz(*b))
            panel.face(0., panel.length, fres, fres + .24, 0., edge if k else case, METAL)
            panel.face(0., panel.length, fres + .015, fres + .091, .014, ink, LIGHT)
        poly = sh.Polygon([w.xz(*q) for q in chord])
        w.mesh.cap(poly, fres, "a5845c" if hotel else "537178", METAL, underside=True)
        if not k:
            w.mesh.cap(poly, fres + .24, edge, METAL)
    for off in (-span + .83, span - .83):
        t = mid + off
        d = out - .53
        w.box(t - .18, t + .18, y - .46, lintel - .35, d - .41, d, brass, METAL, rear=True)
        w.face(t - .064, t + .064, y + .4, lintel - .69, d + .012, ink, LIGHT)
    for k in range(9):
        x = mid + .76 * span * (k - 4) / 4
        a = lintel - .424
        strip(w, ((x - .17, a, .28), (x + .17, a, .28),
                  (x + .17, a, out - .64), (x - .17, a, out - .64)), ink, LIGHT)
    size = min(.84, (width - .8) / (len(title) * .92))
    glyph(w, title, mid, (lintel + top) * .5 + .045, size, .28, ink, stretch=.75, weight=1.3)
    if hotel:
        for t in (mid - span + .64, mid + span - .64):
            w.box(t - .68, t + .68, y - .23, y + .59, .01, out * .36, "99836c", STONE, rear=True)
            w.box(t - .57, t + .57, y + .53, y + 1.14, .04, out * .34, "466339", rear=True)
    stats["hotel_lobbies" if hotel else "mall_entrances"] += 1


# A sign near each named corner, fixed into a building, clear of live road props.
# The first number is a survey station, measured along the original TD lines.
PLATES = {
    "1108247457": ((114, "SALISBURY RD", "梳士巴利道"), (2643, "NATHAN RD", "彌敦道")),
    "1108247313": ((1028, "SCIENCE MUSEUM RD", "科學館道"),),
    "1108243726": ((1937, "CAMERON RD", "金馬倫道"),),
    "1108247351": ((2163, "CARNARVON RD", "加拿分道"),),
    "1108247406": ((2399, "NATHAN RD", "彌敦道"),),
    "1108247412": ((2432, "TSIM SHA TSUI", "尖沙咀"),),
    "1108247309": ((1991, "CAMERON RD", "金馬倫道"),),
}


def plate(w, b, course, y, reach, stats):
    """Double-faced enamel plate on a short steel bracket at a selected junction."""
    if b.id not in PLATES or w.length < 10. or reach < .94:
        return
    for station, en, zh in PLATES[b.id]:
        # Use the outgoing face once at a junction shared by two visible walls.
        end = b.id in {"1108247351", "1108247412", "1108247406"} or station == 114
        xz = w.a if end else w.b
        if abs(course.nearest(xz)[2] - station) > 3.:
            continue
        offset = 1.31 if b.name == "mirador" else .81
        x = offset if end else w.length - offset
        # A whole frontage may pinch at the opposite end. Measure here, from
        # the outside of the mouldings and fins, including both sides of the sign.
        clearance = sh.LineString((w.xz(x - .12), w.xz(x + .12))).distance(course.clear)
        near = 1.21 if b.name in ("sheraton", "crystal") else .68
        far = min(clearance - .06, 3.41)
        if far - near < .87:
            continue
        width = far - near
        height = min(.97, width * .49)
        y += 2.23 if b.name == "mirador" else 1.37
        w.box(x - .075, x + .075, y - height * .49, y + height * .49, -.05, near, "606b71", METAL)
        w.box(x - .062, x + .062, y - height * .5, y + height * .5, near, far, "edf2e7", METAL, rear=True)
        for u, a, c in ((x - .062, near, far), (x + .062, far, near)):
            wall = Wall(w.mesh, w.xz(u, a), w.xz(u, c))
            wall.face(.025, width - .025, y - height * .5 + .027, y + height * .5 - .027,
                      .009, "183b61", METAL)
            size = min(height * .46, width / (len(en) * .78))
            glyph(wall, en, width / 2, y + .23 * height, size, .024, "fbfbf5", stretch=.61, weight=1.12)
            glyph(wall, zh, width / 2, y - .19 * height, height * .45, .024, "fbfbf5")
        stats["bilingual_" + en.lower().replace(" ", "_")] += 1


def layout(w, b, old):
    """Place a wide portal once within a row, with separate shop divisions either side."""
    primary = ENTRIES.get(b.id)
    if (b.id == "1108247313" and w.length < 40.) or (b.id == "1108247309" and w.length < 41.):
        primary = None
    if b.id == "1108247406" and w.dz > -.8:
        primary = None
    if b.id == "1108247412" and w.length < 50:
        primary = None
    return primary if w.length > (20. if old else 22.) else None


def tenants(a, b, old, premium, seed):
    pitch = 4.23 + (seed % 6) * .203 if old else 9.37 if premium else 6.68
    count = max(1, round((b - a) / pitch))
    for i in range(count):
        yield a + (b - a) * i / count, a + (b - a) * (i + 1) / count, None


def sections(a, b, primary, old, premium, seed):
    if primary:
        kind, title, f = primary
        width = b - a
        span = {"passage": 4.55, "plaza": 2.96}.get(kind)
        if span is None:
            span = min(width * .245, 4.09 if title == "PARK HOTEL" else 8.6 if kind == "hotel" else 7.66)
        mid = min(b - span - 3.45, max(a + span + 3.45, a + width * f))
        yield from tenants(a, mid - span, old, premium, seed)
        yield mid - span, mid + span, (kind, title)
        yield from tenants(mid + span, b, old, premium, seed + 1)
    else:
        yield from tenants(a, b, old, premium, seed)


def arcade(w, b, course, poly, y, top, reach, seed, old, signature, stats):
    """Replace a strip of the outer shell by a complete recessed shop interior."""
    if top - y < 3.28 or w.length < 2.65 or reach < .25:
        return False
    if b.name in ("poly", "civic", "art") or b.id in ("1108244133", "1108247245"):
        return public_portico(w, b, y, top, reach, stats)
    if b.id == "1108247457" and w.length > 64. and reach > 1.6:
        return nathan_hotel(w, b, course, poly, y, reach, seed, stats)
    primary = layout(w, b, old)
    premium = bool(signature or primary) and b.name not in ("mirador", "chungking")
    side = min(.35, w.length * .057)
    a, end = side, w.length - side
    depth = 3.46 if primary else 1.14 if old else 1.72
    # Guard acute corners and inner courts, even at the far end of a long street.
    while depth > .16:
        inner = sh.LineString((w.xz(a, -depth), w.xz(end, -depth)))
        if poly.covers(inner):
            break
        depth *= .6
    if depth <= .16:
        return False
    tone = signature or ("2e4246", "f0dba6", "93806a")
    reveal(w, a, end, y, top, depth, tone[2])
    plate(w, b, course, top, reach, stats)
    sign = marquee(w, b, top, reach, stats)
    panel = frieze(w, b, top, reach, stats)
    stats["recessed_frontages"] += 1
    if premium and w.length > 7.:
        # Deep horizontal spandrel at street level. A continuous soffit connects
        # tenancies on the hotel and shopping-centre elevations.
        d = min(reach - .038, 1.53 if primary else .98)
        w.box(0., w.length, top, top + .39, -.05, d, tone[0], METAL)
        w.face(0., w.length, top + .04, top + .146, d + .015, tone[1], LIGHT)
    for i, (u, v, lobby) in enumerate(sections(a, end, primary, old, premium, seed)):
        key = ((seed * 65537) ^ (i * 1597334677)) & 0xffffffff
        if lobby and reach > 1.16 and top - y > 4.28:
            vestibule(w, u, v, y, top, depth, reach, *lobby, tone, stats)
        else:
            if b.id in CAMERON:
                row = CAMERON[b.id]
                trade = row[i % len(row)]
                stats["cameron_curated_bays"] += 1
            elif b.name == "mirador":
                trade = ("tailor", "market", "tailor", "time", "tailor", "cafe")[i % 6]
            elif b.name == "chungking":
                trade = ("exchange", "tea", "market", "exchange", "cafe")[i % 5]
            elif premium:
                trade = ("time", "gallery", "cafe", "tailor", "gallery", "tea")[(i + seed) % 6]
            else:
                trade = TRADES[key % len(TRADES)]
            palette = SIGNS[(key // 37) % len(SIGNS)]
            if premium:
                palette = (tone[0] if i % 3 else palette[0], tone[1], tone[2])
            if trade == "herbs":
                palette = ("942f25", "ffe3a0", "c09b61")
            if old and trade in ("market", "exchange"):
                palette = ("ae3223", "fff1cb", "ecba48") if i % 2 else ("10565e", "ffe6ac", "4ebfb1")
            shop(w, u, v, y, top, min(depth, 1.57), reach, key, trade, old, palette, stats)
            plate_zone = b.id in PLATES and min(w.length - v, u) < 2.
            sign_zone = sign is not None and abs(v - .47 - sign) < 1.77
            panel_zone = panel and panel[0] - .15 < v - .47 < panel[1] + .15
            if old and not (plate_zone or sign_zone or panel_zone) and key % 3 == 0 and reach > .99 and b.roof > top + 5.1:
                choices = SHOP_NAMES[trade]
                name = choices[(key // 7) % len(choices)]
                if b.roof > top + 1.32 + 1.84 * len(name):
                    blade(w, v - .47, top + .38 + .43 * (i % 3), reach, *palette, name)
                    stats["projecting_signs"] += 1
        column(w, u, .087 if old else .144, y, top, -depth, min(.29, reach), tone[2], METAL)
    column(w, end, .087 if old else .144, y, top, -depth, min(.29, reach), tone[2], METAL)
    return True


def campus_gate(w, y, top, reach, stats):
    """The flared campus entrance and the recessed stair behind the truss."""
    mid = w.length * .46
    a, b = mid - 6.15, mid + 6.15
    d = min(2.31, reach - .05)
    head = top - 1.73
    brick = "b16e51"
    reveal(w, a, b, y, top, 5.17, brick)
    # Brick pavilions and their dark bronze screens either side of the doorway.
    for l, r in ((0., a - 5.41), (b + 2.34, w.length)):
        bays = round((r - l) / 3.04)
        for k in range(bays):
            u, v = l + (r - l) * k / bays, l + (r - l) * (k + 1) / bays
            w.face(u + .26, v - .23, y + .16, top - .61, .057, "463b38", METAL)
            for j in range(4):
                t = u + .37 + (v - u - .74) * j / 3
                w.face(t - .058, t + .058, y + .16, top - .61, .085, "786250", METAL)
            column(w, u + .13, .13, y, top - .63, -.02, .33, "b97a59", TILE)
        w.box(l, r, top - .66, top, -.02, .69, "584941", METAL)
    # Bronze-lined inner gate set back from the pale bevel. Behind it the steps
    # and roof truss converge as the car approaches along Science Museum Road.
    w.box(a - 5.41, a, y, top, -.04, d, brick, TILE, top=False)
    w.box(b, b + 2.34, y, top, -.04, d, brick, TILE, top=False)
    w.box(a - 5.41, b + 2.34, top - .28, top, -.17, d + .023, "bb795c", TILE)
    w.face(a - 5.21, a - .11, y + .03, top - .29, d + .022, "cbad88", STONE)
    w.face(a, b, head, top, -3.7, "564735", METAL)
    strip(w, ((a + .71, head, .08), (b - .71, head, .08),
              (b + .04, top - .27, d), (a - .04, top - .27, d)), "ddc2a1", STONE)
    for lo, hi, dv, dw in ((a, a + .71, d, .08), (b - .71, b, .08, d)):
        left, right = (top - .27, head) if dv == d else (head, top - .27)
        strip(w, ((lo, y, dv), (hi, y, dw), (hi, right, dw), (lo, left, dv)), "c5a683", METAL)
    for k in range(4):
        off = .72 + k * .116
        z = .09 - k * .17
        w.box(a + off, b - off, head - k * .12 - .11, head - k * .12,
              z - .2, z, "80634d", METAL, top=False)
        for t in (a + off, b - off):
            column(w, t, .062, y, head - k * .12, z - .2, z, "856a53", METAL)
    for k in range(10):
        h = y + .15 * (k + 1)
        front = -1.96 - .29 * k
        w.box(mid - 3.07, mid + 3.07, h - .17, h, front - .3, front, "af998b", STONE, caps=False)
    for t in (mid - 3.28, mid + 3.28):
        w.box(t - .16, t + .16, y, y + 1.6, -5.15, -1.95, "99644a", TILE)
    w.face(mid - 3.08, mid + 3.08, y + 1.45, head - .53, -5.07, "42535b", GLASS)
    w.face(mid - 5.21, mid + 5.21, head - 1.41, head - 1.27, -1.09, "bb402c", METAL)
    for i in range(10):
        l, r = mid - 5.21 + 1.042 * i, mid - 4.168 + 1.042 * i
        low, high = (head - 1.41, head - .57) if i % 2 else (head - .57, head - 1.41)
        strip(w, ((l, low, -1.08), (r, high, -1.08), (r, high + .11, -1.08),
                  (l, low + .11, -1.08)), "d4442e", METAL)
    for line, h, size in (("THE HONG KONG", 3.75, .38), ("POLYTECHNIC", 3.18, .402),
                          ("UNIVERSITY", 2.58, .415)):
        glyph(w, line, a - 2.65, y + h, size, d + .058, "493b35", stretch=.72, weight=1.41, material=METAL)
    stats["campus_inscriptions"] += 1
    stats["public_arcades"] += 1
    return True


def public_portico(w, b, y, top, reach, stats):
    """Campus colonnade, service doors, parish entrance and transport podium."""
    poly = b.name == "poly"
    if poly and w.length > 28. and top - y > 6.3:
        return campus_gate(w, y, top, reach, stats)
    transport = b.id in ("1108244133", "1108247245")
    station = b.id == "1108243400"
    church = b.id in ("1108243672", "1108242925")
    finish = "a2523e" if poly else "a3a6a1" if transport else "c1b4a6"
    height = top - y
    length = w.length
    bays = max(1, round(length / (6.3 if transport else 4.45)))
    head = top - .87 if height > 3.9 else top - .48
    projection = min(reach - .05, 1.17 if poly else .83)
    w.face(0., length, y, top, 0., "363d45" if transport else "41535b", GLASS, bottom=.44)
    for i in range(bays):
        u, v = length * i / bays, length * (i + 1) / bays
        mid = (u + v) / 2
        if transport:
            w.face(u + .19, v - .19, head - 1.27, head - .33, .053, "505a5e", VENT)
            w.face(u + .63, v - .63, head - .18, head - .07, .084, "e7dbb9", LIGHT)
            w.box(u + .44, v - .44, y - .13, y + .64, -.01, .18, "525959", STONE)
        elif station:
            w.face(u + .16, v - .16, y, head, .052, "8b3f38", VENT if length > 20 else TILE)
            for j in range(3):
                t = u + (v - u) * (j + .5) / 3.
                w.face(t - .39, t + .39, y + 1.49, y + 2.11, .085, "3e5660", GLASS)
            w.face(u + .21, v - .21, y + .83, y + .99, .088, "efe2ca", METAL)
        else:
            w.face(u + .19, v - .19, y + .21, head, .041, "556463" if poly else "476571",
                   GLASS if i % 3 else WARM, bottom=.54)
            w.face(mid - .07, mid + .07, y, head, .076, "a9aca5", METAL)
            w.face(u + .17, v - .17, head - .83, head - .69, .074, "969e9b", METAL)
        column(w, u + .17, .17, y, head, -.01, projection * .78, finish, TILE if poly else STONE)
        if poly:
            for delta, extra in ((.02, .15), (.32, .08)):
                w.box(u - extra, u + .36 + extra, head - delta - .22, head - delta,
                      .03, projection * .92, "d9c7ae", STONE)
    w.box(0., length, head, top, -.03, projection, finish, TILE if poly else STONE)
    w.face(0., length, head + .07, head + .18, projection + .021, "e9d4b1", LIGHT)
    if station and length > 20.:
        glyph(w, "FIRE SERVICES", length / 2, head + .49, .55, projection + .032, "842f25", stretch=.79)
    elif church:
        center = length * .5
        w.box(center - 1.94, center + 1.94, y, head, .07, .24, "664e41", METAL)
        w.face(center - .086, center + .086, y + .62, head - .39, .28, "ead092", LIGHT)
        w.face(center - .72, center + .72, head - 1.23, head - 1.06, .28, "ead092", LIGHT)
    stats["public_arcades"] += 1
    return True


# Exposed return walls found from road-level sightlines into junctions. A return
# can be nearly perpendicular to the carriageway and fail the closest-point test.
# Each entry identifies its own measured wall length, direction and address.
RETURNS = {
    "1810079329": (84.4, -1, "HARBOUR"),
    "1108247410": (51.3, 1, "KOWLOON"),
    "1108247381": (43.5, 1, "CENTRE"),
    "1108243799": (14.6, 1, "GALLERY"),
    "1108247284": (119.5, 1, "TSIM SHA TSUI EAST"),
    "1910270089": (36.5, -1, "SCIENCE"),
    "1108247323": (27.8, -1, "DINING"),
    "1108243749": (16.3, 1, "TAILOR"),
    "1108243726": (18.5, 1, "CAMERON CENTRE"),
    "1108247351": (23.3, -1, "金山茶行"),
    "1108247374": (14.8, 1, "一品冰室"),
    "1108247406": (58.4, 1, "MIRADOR"),
    "1108244211": (24.4, -1, "ALPHA HOUSE"),
    "1108247441": (21.4, 1, "金川士多"),
    "1108247457": (52.2, 1, "20 NATHAN"),
}


def corner(w, b, course, ground, stats):
    """Wrap the plinth, contrasted display band and projecting lips down the side street."""
    if b.id not in RETURNS or not b.grounded:
        return
    length, direction, title = RETURNS[b.id]
    if abs(w.length - length) > .27:
        return
    # Opposing ends of a rectangular podium can be the same length.
    ends = {"1108243799": 970, "1108247284": 1182, "1108247441": 2561, "1910270089": 1238}
    if b.id in ends and abs(course.nearest(w.a)[2] - ends[b.id]) > 3.:
        return
    span = min(w.length, 46. if b.name == "mirador" else 32.)
    a = 0. if direction == 1 else w.length - span
    r = a + span
    guard = sh.LineString([w.xz(a), w.xz(r)]).distance(course.clear)
    if guard < .52:
        return
    d = min(1.87, guard - .09)
    old = 1922. < b.station < 2640. and not b.name
    case, ink, edge = b.palette()[3] or SIGNS[(b.seed // 3) % len(SIGNS)]
    lintel = ground + (3.43 if old else 4.28)
    top = lintel + (1.34 if old else 1.19)
    count = max(2, round(span / 4.83))
    w.box(a, r, ground - .19, ground + .44, -.02, .14, "928b7d", STONE)
    w.box(a, r, lintel, top, -.04, d * .49, case, METAL)
    w.box(a, r, top, top + .26, -.17, d, edge, METAL)
    w.face(a, r, top + .058, top + .157, d + .028, ink, LIGHT)
    w.face(a, r, lintel + .036, lintel + .141, d * .49 + .017, ink, LIGHT)
    size = min(.84, span * .78 / len(title))
    glyph(w, title, (a + r) / 2, (lintel + top) * .5, size, d * .49 + .038,
          ink, stretch=.85 if title.isascii() else 1., weight=1.28)
    for i in range(count):
        u, v = a + span * i / count, a + span * (i + 1) / count
        mid = (u + v) / 2
        w.face(u, v, ground + .42, lintel, .05, "735e49" if old else "405c69",
               WARM if i % 3 else COOL, bottom=.58)
        w.face(mid - .066, mid + .066, ground + .42, lintel, .224, edge, METAL)
        column(w, u + .13, .122, ground + .13, lintel, -.02, .36, edge, METAL)
        if i % 3 == 0:
            tailor(w, u + .34, v - .14, ground + .49, .115, i + b.seed)
        elif i % 3 == 1:
            stock(w, u + .33, v - .12, ground + .46, .123, i + b.seed, "market")
        else:
            w.face(u + .33, v - .12, ground + .52, lintel - .31, .082, "32454e", GLASS)
            for t in (mid - .17, mid + .17):
                w.face(t - .038, t + .038, ground + .98, ground + 1.74, .227, "d5bb8c", METAL)
    stats["turned_fascias"] += 1


# Alternating short, wide projecting signs and the vertical blades in shopfronts.
# Entire frames stay inside the measured strip available over the footway.
MARQUEES = {
    "1108243738": ("金行", "GOLD", "6d1c26", "f2ad39"),
    "1108247333": ("一品", "SILK", "27355a", "86d6cb"),
    "1108243775": ("山茶", "TEA", "164344", "8fdabb"),
    "1108243788": ("天元", "CHANGE", "8c2925", "ffda74"),
    "1108243736": ("星月", "TIME", "263352", "f3bf86"),
    "1108243815": ("金山", "WATCH", "1f473e", "f5c95d"),
    "1108247374": ("一品", "CAFE", "a03e24", "ffe8cf"),
    "1108243994": ("光生", "TEA", "5c2934", "ffd489"),
    "1108243995": ("日光", "TAILOR", "2b5157", "a2edb1"),
    "1108247406": ("星光", "SILK", "852d3e", "ffdf73"),
    "1108244211": ("三元", "GOLD", "1c4958", "ffc85d"),
    "1108247441": ("川口", "DELI", "8b3322", "ffda95"),
    "1108247449": ("金禾", "CHANGE", "244237", "efce78"),
    "1108247447": ("山水", "TEA", "273652", "92d8e8"),
}


def marquee(w, b, top, reach, stats):
    if b.name == "mirador" and w.dx > .9:
        return None
    if b.id not in MARQUEES or reach < 1.29 or w.length < 10.:
        return None
    text, en, shade, accent = MARQUEES[b.id]
    near, far = .22, min(2.91, reach)
    width = far - near
    u = min(5.15, w.length * .32)
    y = top + .71 + .23 * (b.seed % 4)
    height = min(width * .89, 1.92)
    w.box(u - .119, u + .119, y, y + height, near, far, shade, METAL, rear=True)
    for t in (y + .03, y + height - .16):
        w.box(u - .069, u + .069, t, t + .13, -.07, near, "73695d", METAL)
    for x, a, c in ((u - .119, near, far), (u + .119, far, near)):
        p = Wall(w.mesh, w.xz(x, a), w.xz(x, c))
        p.face(.028, width - .028, y + .028, y + height - .028, .013, shade)
        for h in (.036, height - .102):
            p.face(.026, width - .026, y + h, y + h + .061, .035, accent, LIGHT)
        for z in (.026, width - .082):
            p.face(z, z + .057, y + .097, y + height - .102, .035, accent, LIGHT)
        glyph(p, text, width * .5, y + height * .636, height * .49, .043, accent, weight=1.34)
        size = min(height * .27, width * .94 / len(en))
        glyph(p, en, width * .5, y + height * .234, size, .043, "fff3d7", stretch=.68, weight=1.22)
    stats["projecting_marquees"] += 1
    return u


def nathan_hotel(w, b, course, poly, y, reach, seed, stats):
    """Stone podium, tall Nathan Road doorway and lower Salisbury display arcade."""
    length = w.length
    west = length < 90.
    a, end = .36, length - .36
    # The entrance occupies two of the podium's structural bays on Nathan Road.
    # Local U runs north on that face and west on the Salisbury side.
    n = 10 if west else 14
    bay = (end - a) / n
    first = 4 if west else 6
    entrance = a + (first + 1) * bay
    door = 4.33 if west else 3.82
    depth = 3.18
    if not poly.covers(sh.LineString((w.xz(a, -depth), w.xz(end, -depth)))):
        depth = 1.89
    canopy = min(2.11, reach - .14)
    head, mezz = y + 4.28, y + 8.41
    stone, trim, glow = "d0cdc3", "899596", "fedeb0"
    reveal(w, a, end, y, mezz, depth, stone)
    w.face(0., length, mezz, b.roof, 0., stone, TILE, bottom=.83)
    w.box(-.025, length + .025, b.roof - .47, b.roof, -.11, .49, "c8cac4", STONE)
    plate(w, b, course, head + .41, reach, stats)
    # A steel-and-glass overhang turns the street corner. Split it at the full
    # height opening on Nathan Road, where the portico rises by a second storey.
    for l, r in ((0., entrance - door), (entrance + door, length)) if west else ((0., length),):
        w.box(l, r, head - .11, head + .13, -.065, canopy, "98abb0", GLASS)
        w.face(l, r, head - .083, head + .076, canopy + .035, "a9b2ac", METAL)
    for i in range(n):
        l, r = a + i * bay, a + (i + 1) * bay
        t = (l + r) / 2
        knee = b.roof - 3.66
        w.box(l - .071, l + .074, knee, b.roof - .42, -.06, .28, "a8aaa6", METAL, top=False)
        w.face(l + .115, r - .15, b.roof - .64, b.roof - .45, .079, "b6b7af", STONE)
        if i in (first, first + 1):
            continue
        w.box(l, r, head, mezz, -depth, .032, stone, TILE, caps=False, top=False)
        w.face(l + .47, r - .47, head + .19, mezz - .43, .081, "4c5961", GLASS)
        # Tall bronze or ivory art-glass screens are divided by projecting mullions.
        for pos in (l + .58, t, r - .58):
            w.face(pos - .053, pos + .053, head + .19, mezz - .38, .138, trim, METAL)
        w.face(l + .47, r - .47, mezz - 1.03, mezz - .46, .176, "838986", VENT)
        w.face(l + .53, r - .55, head + .3, mezz - 1.11, .112,
               ("989e97", "c4b8a5", "b6c0bd", "9a9e9a")[i % 4], TILE)
        w.box(l - .064, l + .064, head - .23, head - .105, .07, canopy, trim, METAL, top=False)
        column(w, l + .22, .25, y, head, -depth, .31, stone, TILE)
        if (i + int(west)) % 4 == 0:
            doors(w, l + .51, r, y, head, depth * .57, trim, "5c7075", True)
            w.face(l + .51, r, head - .46, head - .31, -.18, glow, LIGHT)
        else:
            w.face(l + .45, r, y, head, -1.06, "897260" if i % 3 else "3f505c", WARM, bottom=.61)
            w.box(l + .45, r, y, y + .51, -1.08, .11, "a9a499", STONE, caps=False)
            trade = ("time", "tailor", "gallery")[(seed + i) % 3]
            if trade == "tailor":
                tailor(w, l + .65, r - .2, y + .51, -.42, i + seed)
            else:
                exhibit(w, l + .65, r - .2, y + .51, -.42, i + seed, trade)
            for z in (l + .55, t - .65, t + .65, r - .09):
                w.face(z - .049, z + .049, y + .39, head, .085, trim, METAL)
            w.face(l + .49, r, head - .77, head - .64, .112, trim, METAL)
            w.face(l + .49, r, head - .33, head, .116, "445355", METAL)
            w.face(l + .51, r - .03, head - .38, head - .31, .125, glow, LIGHT)
            stats["display_" + trade] += 1
        stats["shop_bays"] += 1
    column(w, end - .19, .215, y, head, -depth, .31, stone, TILE)
    # Fluted piers, a dark two-storey curtain wall and a tall steel rain canopy.
    l, r = entrance - door, entrance + door
    tall = mezz if west else head
    for x in (l, r):
        sign = -1. if x < entrance else 1.
        lo, hi = sorted((x, x + sign * (bay - door)))
        column(w, (lo + hi) * .5, (hi - lo) * .5, y, mezz, -depth, .28, stone, TILE)
        w.face(x - .082, x + .082, y, tall, .327, "475258", METAL)
        w.face(x + .27 * sign - .043, x + .27 * sign + .043, y + .46, tall - .54, .357, glow, LIGHT)
    if not west:
        w.box(l, r, head, mezz, -depth, .29, stone, TILE, caps=False)
        glyph(w, "THE ELEGANCE", entrance, head + 2.42, .73, .331, "314955",
              stretch=.64, weight=1.34, material=METAL)
    doors(w, entrance - 2.13, entrance + 2.13, y, y + 3.31, depth * .73,
          "b09b78", "66767a", True)
    for lo, hi in ((l, entrance - 2.13), (entrance + 2.13, r)):
        w.face(lo, hi, y, y + 3.31, .06 - depth, "966f4e", WARM, bottom=.48)
        column(w, (lo + hi) / 2., .092, y, y + 3.31, -depth, -.11, "8c826c", METAL)
    w.face(l, r, y + 3.31, tall, -.09, "374954", GLASS, bottom=.53)
    for k in range(7):
        t = l + (r - l) * (k + .5) / 7.
        w.box(t - .075, t + .075, y + 3.31, tall, -.19, .14, "293941", METAL, top=False)
        z = min(reach - .11, 2.78)
        w.box(t - .06, t + .06, tall - .21, tall - .025, -.03, z, "797f7f", METAL, top=False)
    for h in (y + 3.38, tall - .32):
        w.box(l, r, h, h + .13, -.26, .17, trim, METAL, caps=False)
    if west:
        w.box(l - .19, r + .19, tall - .028, tall + .18, -.23, z, "879ba2", GLASS)
        w.face(l - .2, r + .2, tall - .015, tall + .053, z + .018, glow, LIGHT)
        glyph(w, "20 NATHAN", entrance, tall + 1.7, 1.17, .12, "35444a",
              stretch=.71, weight=1.3, material=METAL)
        glyph(w, "HOTEL   TOWERS", entrance, tall + .7, .42, .12, "35444a", stretch=.79, material=METAL)
    # Matching rounded corner display, split at the surveyed turn in the wall.
    edge = a if west else end
    sign = 1. if west else -1.
    start, stop = sorted((edge, edge + sign * 4.81))
    w.box(start, stop, head + .33, b.roof - .54, -.05, .43, "a5a8a4", METAL)
    for j in range(5):
        pos = edge + sign * (.22 + .88 * j)
        w.face(pos - .055, pos + .055, head + .37, b.roof - .58, .471, "bfc3be", METAL)
    glyph(w, "20", (start + stop) / 2, b.roof - 3.37, 2.47, .513, "325462",
          stretch=.69, weight=1.27, material=METAL)
    stats["hotel_lobbies" if west else "mall_entrances"] += 1
    stats["recessed_frontages"] += 1
    stats["nathan_stone_podiums"] += 1
    return True


def frieze(w, b, y, reach, stats):
    """Custom upper mezzanines and folded promotional panels on the long façades."""
    if reach < 1.4 or w.length < 19. or b.roof < y + 4.67:
        return
    width = w.length
    if b.id in ("1108247406", "1108243726", "1108247420", "1108247381", "1108247293", "1108247313"):
        case, metal, ink = {
            "1108247406": ("6f2542", "b28b69", "ffd893"),
            "1108243726": ("19535a", "598f9a", "ffe29e"),
            "1108247420": ("2d5665", "98afb8", "e9e4ce"),
        }.get(b.id, ("293744", "748c96", "98dce4"))
        label = {"1108247406": "SILK   TAILORS", "1108243726": "CAMERON",
                 "1108247420": "WING ON", "1108247381": "TSIM SHA TSUI",
                 "1108247293": "PLAZA", "1108247313": "KOWLOON"}[b.id]
        # Keep blades and gantries in front of the mezzanine. Compress the
        # unobstructed tall glass display into the central part of the bay.
        mid = width * .54
        radius = min(width * .285, 10.4)
        z = min(reach - .18, 1.08)
        h = y + 4.05
        w.box(mid - radius, mid + radius, y + .56, h, .07, z, case, METAL)
        w.face(mid - radius, mid + radius, h - .22, h - .11, z + .021, metal, LIGHT)
        w.face(mid - radius, mid + radius, y + .61, y + .71, z + .021, ink, LIGHT)
        size = min(1.37, radius * 1.76 / len(label))
        glyph(w, label, mid, y + 2.28, size, z + .04, ink, stretch=.81, weight=1.28)
        stats["mezzanine_panels"] += 1
        return mid - radius, mid + radius
