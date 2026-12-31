"""Original reflective panels. The atlas holds artwork only, no reference photographs."""
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PAGE = 2048
GUTTER = 16
FACE = (640, 200)
WHITE = '#f3f7ee'
S = 2


@lru_cache(maxsize=1)
def typeface():
    return ImageFont.truetype(str(Path(__file__).with_name('course.ttf')), 160,
                              layout_engine=ImageFont.Layout.BASIC)


@lru_cache(maxsize=96)
def lettering(text, width, height):
    font = typeface()
    x, y, r, b = font.getbbox(text)
    mask = Image.new('L', (r-x, b-y))
    ImageDraw.Draw(mask).text((-x, -y), text, font=font, fill=255)
    mask = mask.crop(mask.getbbox())
    ratio = min(width/mask.width, height/mask.height)
    dims = (round(mask.width*ratio*S), round(mask.height*ratio*S))
    return mask.resize(dims, Image.Resampling.LANCZOS)


def label(img, text, rect, fill=WHITE):
    x, y, r, b = rect
    stamp = lettering(text, r-x, b-y)
    left = ((x+r)*S-stamp.width)//2
    top = ((y+b)*S-stamp.height)//2
    img.paste(fill, (left, top, left+stamp.width, top+stamp.height), stamp)


def coords(*values):
    return tuple(round(v*S) for v in values)


def field(width, height):
    """Darken the footing and form a two-stage rolled edge and narrow face border."""
    face = Image.new('RGB', (width*S, height*S))
    d = ImageDraw.Draw(face)
    for y in range(height*S):
        v = y/(height*S)
        color = (int(12-5*v), int(114-20*v), int(82-9*v))
        d.line((0, y, width*S, y), fill=color)
    d.rectangle(coords(0, 0, width-.5, height-.5), outline='#728783', width=2*S)
    d.line(coords(1, height-2, width-1, height-2), fill='#536465', width=S)
    d.line(coords(1, 1, width-1, 1), fill='#d9e0de', width=S)
    d.rounded_rectangle(coords(6, 6, width-7, height-7), radius=7*S,
                        outline='#d1ded4', width=2*S)
    for x in [12, width-13]:
        for y in [12, height-13]:
            d.ellipse(coords(x-1.5, y-1, x+1.5, y+2), fill='#425c54')
            d.ellipse(coords(x-1.5, y-2, x+1.5, y+1), fill='#a2b1a9')
    return face


def ring(img, cx, cy, r, direction):
    # Open ring like the metropolitan loop markers, not a copied official badge.
    d = ImageDraw.Draw(img)
    d.arc(coords(cx-r, cy-r, cx+r, cy+r), 285, 615, fill=WHITE, width=5*S)
    # Mirror only the chevron. The characters are always upright.
    d.polygon(coords(cx+2*direction, cy-r-6, cx+16*direction, cy-r+2,
                     cx+2*direction, cy-r+10), fill=WHITE)
    label(img, 'C1', (cx-r+9, cy-20, cx+r-8, cy+17))


def plate(g):
    img = field(*FACE)
    d = ImageDraw.Draw(img)
    ring(img, 68, 101, 47, g.direction)
    if g.bend:
        # Thin through branch. The bold C1 fork is still several hundred
        # metres ahead, not an instruction to turn right at this gantry.
        d.polygon(coords(130, 42, 143, 63, 134, 63, 134, 120,
                         126, 120, 126, 63, 117, 63), fill=WHITE)
        d.polygon(coords(126, 160, 126, 112, 151, 86, 140, 75, 182, 62,
                         173, 106, 163, 96, 141, 118, 141, 160), fill=WHITE)
    else:
        d.polygon(coords(154, 40, 184, 78, 163, 78, 163, 160,
                         146, 160, 146, 78, 125, 78), fill=WHITE)
    if g.destination.endswith('JCT'):
        label(img, g.name, (194, 31, 390, 105))
        label(img, 'JCT', (397, 51, 477, 101))
    else:
        label(img, g.name, (201, 30, 469, 106))
    label(img, g.english, (199, 122, 472, 168))
    d.line(coords(486, 21, 486, 179), fill='#add0bd', width=2*S)
    label(img, '外回り' if g.direction == 1 else '逆回り', (499, 30, 619, 70))
    label(img, 'OUTER' if g.direction == 1 else 'REVERSE', (510, 79, 608, 98))
    label(img, f'{g.metres}m', (495, 118, 623, 166))
    return img.resize(FACE, Image.Resampling.LANCZOS)


def shield(direction):
    img = field(128, 154)
    label(img, '都環', (21, 12, 107, 42))
    ring(img, 64, 97, 45, direction)
    return img.resize((128, 154), Image.Resampling.LANCZOS)


def warning(right):
    # Grazing incidence on the outer wall compresses the chevron horizontally.
    # The long arms follow the red and white panels around Edo and Shiodome.
    img = Image.new('RGB', coords(416, 76), '#dfdfd5')
    d = ImageDraw.Draw(img)
    d.polygon(coords(12, 3, 199, 3, 402, 38, 199, 73, 12, 73, 183, 38), fill='#be2821')
    # The four-metre artwork is printed across two folded aluminium
    # sections. Add a narrow recessed joint and an upper return. Keep
    # all hardware in the same texture so it filters out with distance.
    for y, colour, width in [(0, '#535b5f', 2), (2, '#edf1eb', 1),
                             (72, '#baafa0', 2), (74, '#60635f', 3)]:
        d.line(coords(0, y, 416, y), fill=colour, width=width*S)
    for x in (1, 208, 415):
        d.line(coords(x, 1, x, 74), fill='#707577', width=2*S)
        d.line(coords(x+1, 2, x+1, 73), fill='#c9cdc8', width=S)
    for x in (8, 201, 215, 408):
        for y in (10, 66):
            d.ellipse(coords(x-2, y-1, x+2, y+3), fill='#6a6760')
            d.ellipse(coords(x-1.8, y-2, x+1.8, y+1), fill='#b4b9b4')
            d.line(coords(x-1, y-2, x+1, y-2), fill='#f5f6eb', width=S)
    img = img.resize((416, 76), Image.Resampling.LANCZOS)
    return img if right else img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)


def advisory():
    img = Image.new('RGB', coords(504, 80), '#151e21')
    label(img, '急カーブ', (21, 9, 302, 70), '#ffc372')
    label(img, '減速', (321, 9, 478, 70), '#ff6145')
    d = ImageDraw.Draw(img)
    for y in range(0, 80*S, 5):
        d.line((0, y, 504*S, y), fill='#461b0c', width=1)
    d.rectangle(coords(0, 0, 503, 79), outline='#52615e', width=3*S)
    return img.resize((504, 80), Image.Resampling.LANCZOS)


def mainline():
    """Short reassurance after the last merge. No arrows to closed exits."""
    im = field(192, 154)
    label(im, '本線', (30, 16, 162, 72))
    label(im, 'MAIN LINE', (23, 79, 169, 101))
    ImageDraw.Draw(im).polygon(coords(87, 108, 105, 108, 105, 122, 124, 122,
                                      96, 141, 68, 122, 87, 122), fill=WHITE)
    return im.resize((192, 154), Image.Resampling.LANCZOS)


def bridge_plate(origin):
    """Fit the two small roadside plates in the strip below the turn arrows."""
    w = 248 if origin else 174
    im = field(w, 52)
    d = ImageDraw.Draw(im)
    if origin:
        # Routes radiate from the copper datum on the bridge below.
        for i in range(7):
            t = i*(2*np.pi/7)
            x, y = 34+15*np.sin(t), 26-15*np.cos(t)
            d.line(coords(34, 26, x, y), fill=WHITE, width=2*S)
            d.ellipse(coords(x-2, y-2, x+2, y+2), fill=WHITE)
        d.ellipse(coords(30, 22, 38, 30), fill=WHITE)
        label(im, '日本国道路元標', (55, 11, 231, 41))
    else:
        # A simple arch and river parapet, legible even at the lower mips.
        d.rectangle(coords(17, 21, 51, 34), fill=WHITE)
        d.ellipse(coords(21, 24, 47, 46), fill='#09694e')
        d.line(coords(17, 16, 51, 16), fill=WHITE, width=2*S)
        for x in (18, 26, 34, 42, 50):
            d.line(coords(x, 14, x, 24), fill=WHITE, width=2*S)
        label(im, '日本橋', (57, 11, 156, 41))
    return im.resize((w, 52), Image.Resampling.LANCZOS)


def tile(g):
    return f'{g.direction}/{g.name}'


def rectangles(gates):
    assert len(gates) == 24
    return {
        **{tile(g): (16+672*(i%3), 16+232*(i//3), *FACE) for i, g in enumerate(gates)},
        'shield': (16, 1872, 128, 154),
        'reverse_shield': (1680, 1872, 128, 154),
        'left': (192, 1872, 416, 76),
        'right': (656, 1872, 416, 76),
        'advisory': (1120, 1872, 504, 80),
        'mainline': (1840, 1872, 192, 154),
        'bridge': (192, 1980, 174, 52),
        'origin': (656, 1980, 248, 52),
    }


def draw(out, gates):
    atlas = Image.new('RGB', (PAGE, PAGE), '#304641')
    layout = rectangles(gates)
    images = {tile(g): plate(g) for g in gates}
    images.update(shield=shield(1), reverse_shield=shield(-1), left=warning(False),
                  right=warning(True), advisory=advisory(), mainline=mainline(),
                  bridge=bridge_plate(False), origin=bridge_plate(True))
    used = Image.new('1', atlas.size)
    for key, image in images.items():
        x, y, w, h = layout[key]
        assert (w, h) == image.size
        padded = Image.fromarray(np.pad(np.asarray(image),
                                        ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0)), mode='edge'))
        r = (x-GUTTER, y-GUTTER, x+w+GUTTER, y+h+GUTTER)
        assert min(r) >= 0 and max(r) <= PAGE and used.crop(r).getbbox() is None
        used.paste(1, r)
        atlas.paste(padded, r)
    atlas.save(out, compress_level=9)


def rectangle_uv(rect, x0=0., x1=1.):
    x, y, w, h = rect
    a, b = x+.5+x0*(w-1), x+.5+x1*(w-1)
    return np.array([[a, y+.5], [b, y+.5], [b, y+h-.5], [a, y+h-.5]]) / PAGE
