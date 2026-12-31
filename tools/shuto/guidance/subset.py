"""Rebuild only the lettering source used for the C1 reference atlas (OFL 1.1)."""
import argparse
import hashlib
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from route_signs import NAMES


UPSTREAM = 'c2f3b4d463500a2ddcd3849cded1fceeb9fd6d1c32e6cbecd568453ba50fc68f'
LETTERS = ('0123456789 ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz'
           '都環外回り逆本線急カーブ注意減速日国道路元標'
           + ''.join(NAMES))


def build(source, output):
    if hashlib.sha256(source.read_bytes()).hexdigest() != UPSTREAM:
        raise ValueError('The Noto Sans JP source changed. Review before re-subsetting.')
    font = TTFont(source, recalcTimestamp=False)
    options = subset.Options()
    options.hinting = False
    options.layout_features = []
    options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
    sub = subset.Subsetter(options)
    sub.populate(text=LETTERS)
    sub.subset(font)
    instantiateVariableFont(font, {'wght': 650}, inplace=True)
    assert set(map(ord, LETTERS)) <= set(font.getBestCmap())
    # Retain the original copyright and licence, give the cut-down face
    # an unambiguous non-reserved family and PostScript name.
    family = 'C1 Course Signs'
    names = font['name']
    for key, value in ((1, family), (2, 'Regular'), (3, family+' 1.0'),
                       (4, family), (6, 'C1CourseSigns-Regular')):
        names.removeNames(nameID=key)
        names.setName(value, key, 3, 1, 0x0409)
    font.save(output)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('source', type=Path)
    cli.add_argument('output', type=Path)
    args = cli.parse_args()
    build(args.source, args.output)
