"""Build the original C1 surroundings from the reduced Tokyo surveys."""
import argparse
import hashlib
import json
import shutil
from pathlib import Path

import numpy as np
from circuit import Circuit
from crossings import crossings
from details import approach_wings
from engineering import lane_count, sweep
from ground import Ground
from mesh import Mesh
from network import gsi_decks, inner_decks
from piers import Supports
from planting import plant
from verify import validate

DATA = Path(__file__).with_name('data')


def inputs(survey):
    expected = json.loads((DATA/'sha256.json').read_text())
    for name, digest in expected.items():
        if hashlib.sha256((survey/name).read_bytes()).hexdigest() != digest:
            raise ValueError(f'Unexpected Tokyo city input {name}. Review the source edition.')
    return expected


def build(centre, profile, survey, out):
    out.mkdir(exist_ok=True, parents=True)
    hashes = inputs(survey)
    c = Circuit(centre, profile)
    g = Ground(c, survey)
    mesh = Mesh()
    decks = [*gsi_decks(c, survey), *inner_decks(c), *crossings(c, g)]
    g.cut_adjacent(mesh, decks)
    g.draw(mesh)
    approach_wings(mesh, c)
    for j, deck in enumerate(decks):
        sweep(mesh, deck, c, j)
    report = {'inputs': hashes, 'piers': Supports(mesh, c, g, decks).draw(decks)}
    print('Surveyed ground and deck mesh', sum(mesh.count.values()), flush=True)
    report['planting'] = plant(g, decks, out/'trees.csv')
    report['mesh'] = mesh.save(out/'terrain.npz')
    shader = Path(__file__).resolve().parents[3]/'game/assets/shaders/c1_ground.gdshader'
    shutil.copyfile(shader, out/shader.name)
    report['shader_sha256'] = hashlib.sha256(shader.read_bytes()).hexdigest()
    report['decks'] = [
        {'name': d.name, 'kind': d.type, 'length_m': round(float(d.s[-1]), 2),
         'painted_lanes': lane_count(d) if d.type not in ('rail', 'walk') else 0,
         'max_grade': round(float(np.max(abs(np.diff(d.y)/np.diff(d.s)))), 5),
         'deck_sample_matches': d.observed, 'samples': d.samples} for d in decks
    ]
    report['water'] = [{'name': n, 'level_m': z, 'area_m2': round(p.area, 1)} for n, z, p in g.shore]
    report['fallback_dem_at_road'] = int(np.count_nonzero(g.fallback(c.xy) > .5))
    report['missing_dem_at_road'] = int(np.count_nonzero(g.missing(c.xy) > .5))
    report['trees_sha256'] = hashlib.sha256((out/'trees.csv').read_bytes()).hexdigest()
    report['checks'] = validate(c, out/'terrain.npz', out/'trees.csv')
    (out/'report.json').write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n')
    print(json.dumps(report['checks']))
    checks = report['checks']
    assert not checks['clearance_hits'] and not checks['stress_hits']
    assert not checks['missing_ground']
    assert checks['promenade_triangles'] == report['mesh']['groups']['Kawabata path']
    assert checks['trees'] == sum(report['planting'].values())
    assert not report['missing_dem_at_road']
    assert max(deck['max_grade'] for deck in report['decks']) <= .10
    assert all(v['observed'] == v['found'] for v in checks['cover'].values())
    assert 140000 <= checks['triangles'] <= 240000
    return report


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ('centre', 'profile', 'survey', 'out'):
        cli.add_argument(name, type=Path)
    args = cli.parse_args()
    build(args.centre, args.profile, args.survey, args.out)
