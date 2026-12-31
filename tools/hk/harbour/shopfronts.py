"""Street-scale detailing. All glyph paths, shop names, motifs and colours are original."""
from math import hypot

from mesh import COOL, FLATS, GLASS, LIGHT, METAL, SIGN, STONE, TILE, VENT, WARM, Wall, tint

# Hand-drawn centre lines on a ten-unit em, with positive Y down.
STROKES = {
    "一": "15 95",
    "洋": "11 23,14 25,28 19,41 53,81 73,33 93,45 85,37 97,63 69",
    "布": "13 93,51 44 26 17,38 35 95 98 88,64 69",
    "西": "11 91,13 93 99 19 13,41 45 36 27,61 66 87",
    "衣": "51 52,13 93,53 36 17,36 39 58,54 66 99,95 76",
    "店": "51 52,92 22 26 19,52 56,54 94,36 86 89 39 36",
    "房": "21 91,22 82 84 24,22 26 19,55 56,36 96,56 47 39,47 87 89 79",
    "太": "14 94,51 54 46 29 19,54 66 89 99,47 58",
    "空": "51 52,14 12 92 94,42 34 15,62 64 75 95,36 76,56 59,19 99",
    "日": "21 81 89 29 21,25 85",
    "月": "19 27 21 81 89 69,24 84,26 86",
    "星": "21 81 84 24 21,22 82,36 26 17,26 86,55 59,37 87,19 99",
    "光": "51 55,12 34,92 74,15 95,45 37 19,65 68 79 99 97",
    "木": "14 94,51 59,54 27 18,54 77 98",
    "山": "51 58,13 18 98 93",
    "大": "14 94,51 54 46 29 19,54 66 89 99",
    "中": "13 93 97 17 13,51 59",
    "小": "51 59 39,34 26 17,74 96",
    "川": "21 26 19,51 58,81 89",
    "上": "51 59,54 94,19 99",
    "十": "14 94,51 59",
    "王": "11 91,25 85,19 99,51 59",
    "天": "21 81,14 94,51 55 46 29 19,55 66 89 99",
    "生": "31 23 14,23 93,26 86,19 99,51 59",
    "金": "14 32 51 73 94,34 74,26 86,54 59,27 38,87 78,19 99",
    "品": "31 71 74 34 31,16 46 49 19 16,66 96 99 69 66",
    "禾": "81 22,14 94,52 59,54 27 18,54 77 98",
    "茶": "12 92,31 33,71 73,15 34 53 74 95,26 86,55 59,37 19,77 99",
    "文": "51 52,13 93,33 46 69 99,73 66 39 19",
    "元": "21 81,14 94,44 37 19,64 68 79 99 97",
    "行": "31 12,34 16,26 29,51 91,44 94,74 79 59",
    "本": "14 94,51 59,54 27 18,54 77 98,37 77",
    "和": "51 12,14 54,32 39,34 17,34 56,63 93 98 68 63",
    "口": "12 92 98 18 12",
    "三": "21 81,25 85,19 99",
    "水": "51 59 39,14 34 27 18,54 76 98,93 65",
    "冰": "11 23,16 28,61 69 59,34 54 46 28,64 76 98,93 74",
    "室": "51 52,14 12 92 94,34 74,54 36 76 65,27 87,57 59,19 99",
    "具": "21 81 87 27 21,23 83,25 85,17 97,48 29,68 89",
    "百": "11 91,51 43,23 83 89 29 23,26 86",
    "香": "81 12,14 94,52 55,54 16,54 96,26 86 89 29 26,27 87",
    "米": "51 59,12 33,92 73,15 95,55 28 19,55 78 99",
    "士": "51 58,14 94,28 88",
    "多": "41 23,41 81 54 15,33 44,65 37,65 95 68 29,47 68",
    "平": "11 91,22 34,82 74,15 95,51 59",
    "安": "51 52,14 12 92 94,15 95,43 36 88,74 67 39 19",
    "工": "21 81,51 59,19 99",
    "坊": "31 38,14 44,18 47,71 72,53 93,63 66 49,65 95 89 79",
    "尖": "51 54,33 14,73 94,16 96,55 46 39 19,56 77 99",
    "沙": "11 22,14 24,28 19,61 65 55,43 34,83 95,96 68 39",
    "咀": "12 42 47 17 12,59 51 81 89,54 84,56 86,39 99",
    "加": "13 53 59 49,31 36 19,62 92 98 68 62",
    "分": "41 23 14,61 83 94,25 85 79 59,45 37 19",
    "道": "11 22,14 24 27 19,27 48 99,41 52,81 72,32 92,62 53,43 83 87 47 43,45 85,46 86",
    "巴": "12 92 95 15,52 55,12 18 29 89 98 97",
    "利": "51 12,14 54,32 39,34 17,34 56,72 76,91 99 79",
    "科": "51 12,14 54,32 39,34 17,34 56,61 72,64 75,56 96,81 89",
    "0": "31 71 92 98 79 39 18 12 31",
    "1": "23 51 59,29 89",
    "2": "12 31 71 92 94 19 99",
    "3": "12 31 71 92 94 75 45,75 96 98 79 39 18",
    "4": "77 17 71 79,77 97",
    "5": "91 11 15 35 75 96 98 79 39 18",
    "6": "92 71 31 12 18 39 79 98 96 75 15",
    "7": "11 91 39",
    "8": "31 71 92 94 75 35 14 12 31,35 16 18 39 79 98 96 75",
    "9": "18 39 79 98 92 71 31 12 14 35 95",
    "B": "19 11 71 92 94 75 15,75 96 98 79 19",
    "J": "31 91 98 79 39 18 17",
    "P": "19 11 71 92 94 75 15",
    "V": "11 59 91",
    "X": "11 99,19 91",
    "Y": "11 55 91,55 59",
    "Z": "11 91 19 99",
    "A": "19 51 99,36 76",
    "C": "92 71 31 12 18 39 79 98",
    "D": "11 61 93 97 69 19 11",
    "E": "91 11 19 99,15 75",
    "F": "91 11 19,15 75",
    "G": "92 71 31 12 18 39 79 98 95 55",
    "H": "11 19,91 99,15 95",
    "I": "21 81,51 59,29 89",
    "K": "11 19,91 15 99",
    "L": "11 19 99",
    "M": "19 11 56 91 99",
    "N": "19 11 99 91",
    "O": "31 71 92 98 79 39 18 12 31",
    "Q": "31 71 92 98 79 39 18 12 31,66 99",
    "R": "19 11 71 92 94 75 15,55 99",
    "S": "92 71 31 12 14 35 75 96 98 79 39 18",
    "T": "11 91,51 59",
    "W": "11 39 55 79 91",
    "U": "11 18 39 79 98 91",
    " ": "",
    "心": "15 17,34 38 49 79 87,42 63,75 97",
}

# A sixteen-unit em for street plates whose traditional characters are denser.
FINE_STROKES = {
    "服": "1e 26 22 62 6e 5e,25 65,29 69,8e 82 d2 d5 b5,87 d7 bb 9e,97 ab ee",
    "廣": "81 82,3e 44 43 e3,55 d5,72 77, b3 b7,77 b7,59 d9 dc 5c 59,99 9c,7d 4e,bd ee",
    "場": "31 3b,15 55,1c 5a,72 d2 d6 76 72,74 d4,58 e8,88 6a 4b,7a ea de ce,aa 8d 6e,ca ad 9e",
    "藥": "12 e2,51 53,a1 a3,54 44 15 25 34 17 47 37,84 64 68 a8 a4 64,66 a6,c4 b6 d6 e4 c8 e8,1a ea,88 8e,7b 4d 1e,9b cd ee",
    "港": "11 32,15 36,29 1e,53 d3,71 76,b1 b6,46 e6,86 69 49,b6 d9 e9,79 b9 bb 7b,79 7d 8e ce dd",
    "彌": "11 41 45 15 18 48 4e 2e,61 e1,92 64,b2 e4,6e 65 e5 ee de,a1 ae,76 99,96 79,7a 9d,9a 7d,b6 d9,d6 b9,ba dd,da bd",
    "敦": "41 42,13 83,25 65 68 28 25,29 69 4b 4e 3e,1c 7b,b1 96,95 e5,d5 ca 8e,96 ab ee",
    "拿": "15 53 81 b3 e5,54 b4,46 c6 c8 48 46,ba 4a,3c dc,2d ed,8a 8f 6f",
    "梳": "31 3e,14 54,35 18,35 57,a1 a3,63 e3,93 67 d7,c5 e7,79 7c 5e,a9 ae,c9 cd de ee ec",
    "馬": "eb de be,2a 22 d2,25 b5,28 c8,2b eb,82 8b,2c 1e,5c 6e,8c 9e,bc ce",
    "倫": "61 16,45 4e,66 92 a1 e5,85 d5,6e 67 e7 ee de,69 e9,97 9d,b7 bd",
    "學": "61 32 37,34 54,36 56,b2 d2 d7,b4 d4,b6 d6,72 95,92 75,76 97,78 96,19 18 e8 e9,5a ba 8c 8e 6e,2c dc",
    "館": "15 41 64,33 44,2e 25 65 68 28,26 66,2e 5c,4a 6d,a1 b2,83 e3 e5,83 85,95 d5 d8 98,95 9d dd da 9a",
}

# Ground sign case, raised lettering and trim.
SIGNS = (("803629", "ffdf91", "b77941"), ("25454b", "f2e4c4", "5ba69c"),
         ("47343c", "f2ceb0", "ba774f"), ("ad4930", "fff1d5", "d39952"),
         ("293245", "dce5db", "698693"), ("265955", "f4ce88", "8ebbb2"),
         ("86603f", "f6e6bd", "ddb672"), ("382f2b", "ecba75", "927150"),
         ("743d46", "fdc7ae", "bf856e"), ("325061", "98dded", "588795"))
GLAZING = ("38474b", "445965", "695852", "4f5759", "46616c", "535754", "5d574c", "3c4749")
METALS = ("74685c", "505256", "737879", "535456", "988365")


def glyph(w, text, mid, y, size, depth, colour, vertical=False, stretch=1., weight=1., material=SIGN):
    """Wall U grows leftward from the viewer. Keep letters readable from the front."""
    for k, ch in enumerate(text):
        offset = (k - .5 * (len(text) - 1)) * size * 1.18
        left = mid + (.5 * size - (0 if vertical else offset)) * stretch
        top = y + .5 * size - (offset if vertical else 0)
        unit = size / (16. if ch in FINE_STROKES else 10.)
        strokes = FINE_STROKES.get(ch) or STROKES[ch]
        for path in strokes.split(","):
            coords = [(left - int(p[0], 16) * unit * stretch, top - int(p[1], 16) * unit) for p in path.split()]
            for (ax, ay), (bx, by) in zip(coords, coords[1:]):
                u, v = bx - ax, by - ay
                length = hypot(u, v)
                radius = weight * size * (.032 if ch in FINE_STROKES else .044)
                du, dv = -radius * v / length, radius * u / length
                q = ((ax - du, ay - dv), (bx - du, by - dv), (bx + du, by + dv), (ax + du, ay + dv))
                w.mesh.quad(tuple(w.point(x, h, depth) for x, h in q), colour, material)


def blade(w, x, y, reach, case, label, edge, text):
    """Two-sided projecting sign on metal wall brackets."""
    r = min(1.34, reach - .35)
    if r < .57:
        return
    y1 = y + .82 + 1.36 * len(text) * r
    for h in (y + .3, y1 - .3):
        w.box(x - .047, x + .047, h, h + .1, .03, .48, "58504b", METAL)
    w.box(x - .12, x + .12, y, y1, .32, .32 + r, case, METAL, rear=True)
    for side in (-1, 1):
        near, far = .32, .32 + r
        if side == 1:
            near, far = far, near
        face = Wall(w.mesh, w.xz(x + side * .12, near), w.xz(x + side * .12, far))
        face.face(.06, r - .06, y + .09, y1 - .09, .009, case)
        face.face(.04, .08, y + .12, y1 - .12, .023, edge, LIGHT)
        face.face(r - .08, r - .04, y + .12, y1 - .12, .023, edge, LIGHT)
        glyph(face, text, r * .5, (y + y1) * .5, r * .89, .038, label, vertical=True)


def upper(w, lo, hi, reach, seed, material, tone, old, deep, stats):
    """Bays, air conditioners, sills, pilasters and horizontal sunshades."""
    width = w.length
    if hi - lo < 3. or width < 2.35 or reach < .32:
        return
    panel = tint(tone, .77)
    pilaster = tint(tone, .91)
    projection = min(reach, .39 + (seed % 6) * .055)
    floors = min(18, max(1, round((hi - lo) / (3.14 if old else 3.64))))
    step = (hi - lo) / floors
    spans = max(1, round(width / (4.35 if old else 5.65)))
    banded = old or seed % 4 != 2
    for k in range(spans + 1):
        u = .14 + (width - .28) * k / spans
        r = .135 if old else min(.44, width * .043)
        if not banded or k in (0, spans) or k % 2 == 0:
            w.box(u - r, u + r, lo, hi, -.04, projection, pilaster if old else panel, STONE, top=False)
    if banded:
        # Relief is concentrated in the portion of the elevation visible from street height.
        for floor in range(min(floors, 9 if old else 12 if deep else 7)):
            y = lo + floor * step
            thick = .23 if old else .35
            w.box(0., width, y, y + thick, -.04, projection * .78, panel, TILE if old else METAL, caps=False, top=False)
            if old and floor < 4 and deep:
                for j in range(spans):
                    u = j * width / spans + .32
                    v = (j + 1) * width / spans - .32
                    if v - u < 1.25:
                        continue
                    glass = GLAZING[(seed + j + floor * 5) % len(GLAZING)]
                    h = min(y + step - .18, y + 2.64)
                    d = projection * .64
                    # Narrow returns make the bay visible obliquely down Cameron Road.
                    w.box(u, v, y + .47, h, -.015, d, glass, GLASS, top=False)
                    w.face(u + .14, v - .12, y + .68, h - .12, d + .028, glass,
                           (GLASS, WARM, GLASS, COOL, GLASS)[(seed + j + floor * 3) % 5])
                    for f in (.3, .67):
                        x = u + (v - u) * f
                        w.face(x - .044, x + .044, y + .51, h, d + .062, "989696", METAL)
                    if (seed + floor * 13 + j * 37) % 4 == 0 and reach > .76:
                        w.box(v - .92, v - .09, y + .37, y + .99, d, .71, "c2bbb0", METAL)
                        w.face(v - .84, v - .16, y + .46, y + .89, .725, "67645e", VENT)
                        stats["condensers"] += 1
                    stats["bay_windows"] += 1
    if hi - lo > 9.5 and not old and material != FLATS:
        for y in (lo + .49, hi - .77):
            w.face(.06, width - .06, y, y + .19, projection + .046, "d6c392", LIGHT)
