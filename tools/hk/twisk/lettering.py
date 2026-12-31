"""Original single-line lettering drawn on a 16 x 16 construction grid. No font files."""
import numpy as np

from model import front, point, unit, v3, UP


# Hex pairs mark x,y pen positions, read from the upper left. '/' lifts the pen.
GLYPHS = {
    "元": "33 c3/16 e6/56 59 4b 2d 1e/96 9d ae de ec",
    "朗": "31 42/2d 23 73 79 29/26 76/2c 1e 5c/4a 7d/7e 8b 92 d2 de be/96 d6/9a da",
    "英": "13 e3/51 55/a1 a5/2b 27 c7 cb/1b eb/75 79 6b 4d 1e/8b ad de",
    "雄": "14 84/41 47 2b 1c/57 3c 7b/69 8d/b1 94 76/94 9e/94 e4/c1 d3/b4 be/97 d7/9a da/9d ed",
    "亭": "71 82/13 e3/45 b5 b7 47 45/19 18 e8 ea/4a ba/8a 8e 6e",
    "大": "15 e5/71 75 68 5a 3c 1e/86 a9 bb ee",
    "帽": "26 24 64 6b 5b/41 4e/24 2b/82 d2 d6 86 82/84 d4/88 d8 de 8e 88/8a da/8c dc",
    "山": "71 7c/24 2c dc d4/dc de",
    "道": "12 34/17 37 3b 1d/3b 5d 8e ee/71 83/c1 b3/53 e3/93 85/65 d5 dc 6c 65/67 d7/6a da",
    "川": "32 39 2c 1e/73 7c/d1 de",
    "龍": "31 42/13 73/24 35/64 55/16 76/2e 28 68 6e 5e/2a 6a/2c 6c/91 96 d6 d4 94/92 d2/98 d8/98 9d ae de ec/9a da/9c dc",
    "茶": "13 e3/51 55/a1 a5/75 58 29 1a/75 98 c9 ea/49 b9/77 7e/5b 2e/9b ce",
    "A":"1e 71 81 ee/4a ba", "B":"2e 21 a1 d3 d6 a7 27/a7 da dc ae 2e",
    "C":"e3 b1 51 23 1a 4e be ed", "D":"2e 21 91 d4 db 9e 2e",
    "E":"e1 21 2e ee/27 c7", "F":"e1 21 2e/27 c7", "G":"d3 b1 51 23 2c 5e ce dc d8 98",
    "H":"21 2e/d1 de/27 d7", "I":"31 c1/71 7e/3e ce", "J":"31 d1/d1 dc ae 5e 2a",
    "K":"21 2e/d1 28/67 de", "L":"21 2e de", "M":"2e 21 78 d1 de",
    "N":"2e 21 de d1", "O":"51 b1 d3 dc be 5e 2c 23 51", "P":"2e 21 b1 d3 d6 b8 28",
    "Q":"51 b1 d3 dc be 5e 2c 23 51/99 ee", "R":"2e 21 b1 d3 d6 b8 28/78 de",
    "S":"d3 b1 51 23 25 47 b8 da dc be 5e 2c", "T":"11 e1/71 7e",
    "U":"21 2b 5e ae db d1", "V":"11 7e e1", "W":"11 4e 77 be e1",
    "X":"21 de/d1 2e", "Y":"11 78 e1/78 7e", "Z":"11 e1 1e ee",
    "0":"51 b1 d3 dc be 5e 2c 23 51", "1":"34 71 7e/3e ce",
    "2":"23 51 b1 d3 d5 2d 2e de", "3":"21 d1 87 b7 d9 dc be 4e 2c",
    "4":"b1 29 e9/b1 be", "5":"d1 31 26 b6 d8 dc be 5e 2c",
    "6":"c1 61 34 2a 4e be db d9 b7 57 28", "7":"21 d1 6e",
    "8":"51 b1 d3 d5 b7 57 25 23 51/57 29 2c 5e be dc d9 b7",
    "9":"d7 a9 59 27 23 51 b1 d4 da bd 7e 3d",
}


def label(mesh, text, centre, axis, level, height, rgb, stretch=1., stroke=None, mat=12):
    """Draw a line centred horizontally at its baseline, facing front(axis)."""
    widths = [(.42 if ch==" " else .64 if ch.isascii() else 1.)*stretch for ch in text]
    spacing = .105*stretch
    pen = -(sum(widths)+spacing*(len(widths)-1))*.5
    origin = point(centre,level)
    u = v3(axis)
    normal = v3(front(axis))
    for char,width in zip(text,widths):
        if char!=" ":
            weight = height * (stroke or (.09 if char.isascii() else .065))
            for path in GLYPHS[char].split("/"):
                coords = np.array([[int(a,16)/15,int(b,16)/15] for a,b in path.split()])
                coords[:,0] = pen + coords[:,0]*width
                coords[:,1] = 1.-coords[:,1]
                for a,b in zip(coords,coords[1:]):
                    tangent = unit(b-a)
                    radial = np.array([-tangent[1],tangent[0]])
                    span = (u*tangent[0]+UP*tangent[1])*weight*.33
                    edge = (u*radial[0]+UP*radial[1])*weight*.5
                    start = origin + (u*a[0]+UP*a[1])*height - span
                    end = origin + (u*b[0]+UP*b[1])*height + span
                    mesh.patch([start-edge,end-edge,end+edge,start+edge],normal,rgb,mat)
        pen += width+spacing
