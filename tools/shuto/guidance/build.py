"""Make two mutually exclusive sign meshes sharing one mip-safe C1 atlas."""
import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'road'))
from survey import Survey
from structure import wall_height

import hardware
import lettering
import route_signs


def build(source, out):
    out.mkdir(exist_ok=True, parents=True)
    q = Survey(source)
    cuts = wall_height(q)
    signs = {d: route_signs.gates(q, source, d) for d in (1, -1)}
    ordered = signs[1]+signs[-1]
    rects = lettering.rectangles(ordered)
    lettering.draw(out/'atlas.png', ordered)
    report = {'rects': rects}
    for key, direction in [('guidance', 1), ('return', -1)]:
        model = hardware.Mesh(rects)
        for gate in signs[direction]:
            hardware.overhead(model, q, gate, cuts)
        for i, side in route_signs.shields(q, signs[direction]):
            hardware.marker(model, q, i, side, direction)
        bridge, frame = route_signs.nihonbashi(q)
        hardware.bridge_markers(model, q, bridge, direction)
        hardware.confirmation(model, q, frame, direction)
        for a, b, side in route_signs.bends(q):
            hardware.chevrons(model, q, a, b, side, direction)
        model.export(out/(key+'.npz'))
        report[key] = model.groups
        print(key, model.count, 'triangles,', len(model.groups), 'assemblies')
    (out/'placements.json').write_text(
        json.dumps(report, indent=2, ensure_ascii=False)+'\n', encoding='utf-8')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('source', type=Path, help='Folder containing alignment/ and elevation/')
    cli.add_argument('out', type=Path)
    args = cli.parse_args()
    build(args.source, args.out)
