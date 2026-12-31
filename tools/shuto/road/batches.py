"""Partition the Tokyo survey meshes into Godot visibility cells."""
import argparse
from pathlib import Path
import shutil
import sys

import numpy as np
from survey import Survey

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'hk'))
from cells import surface


def trees(study, stage):
    """Bake spill into unused instance alpha. Keep transforms and bark/leaf tints."""
    q = Survey(study)
    tips = np.array([q.p[i]+q.r[i]*(x-np.sign(x)*1.78)+[0., 8.6, 0.]
                     for i, x in q.lamps])
    source = study/'structures'/'trees.csv'
    rows = np.loadtxt(source, dtype=float, delimiter=',', skiprows=1)
    power = np.zeros(len(rows))
    for i in range(0, len(rows), 128):
        group = rows[i:i+128]
        crown = group[:, :3].copy()
        crown[:, 1] += .71*group[:, 3]
        delta = tips[None, :, :]-crown[:, None, :]
        # Beyond the coping, soft indirect light reaches the outer
        # leaves. A deep overpass or a high canopy excludes this pool.
        height = np.clip((11.5-abs(delta[:, :, 1]-1.7))*.14, 0., 1.)
        radius = np.linalg.norm(delta[:, :, [0, 2]], axis=2)
        gap = np.maximum(0., radius-.38*group[:, 4, None])
        spill = np.maximum(0., 1.-gap/29.)**2 * height
        power[i:i+len(group)] = spill.max(axis=1)
    assert rows.shape[1] == 9 and 0 < (power > .05).sum() < len(power)
    print('C1 lamps', len(tips), 'trees', len(rows), 'spill >5%', (power > .05).sum(),
          'peak', round(float(power.max()), 4))
    np.savetxt(stage/'trees.csv', np.c_[rows, power], delimiter=',', fmt='%.6f',
               header='x,y,z,height,width,turn,r,g,b,spill', comments='')


def export(study, stage, layers):
    # Skyline comes from taller, more distant clusters. The inner surfaces
    # of the tunnels should stop drawing after the next turn.
    sources = {
        'terrain': ('structures',214), 'district': ('architecture',220),
        'landmarks': ('architecture',255), 'skyline': ('architecture',650),
        'deck': ('road',182), 'bores': ('road',134),
        'guidance': ('guidance',188), 'return': ('guidance',188),
    }
    stage.mkdir(parents=True,exist_ok=True)
    for layer in layers:
        if layer=='woods':
            trees(study, stage)
            continue
        if layer=='boards':
            shutil.copyfile(study/'guidance/atlas.png', stage/'atlas.png')
            continue
        group, size = sources[layer]
        folder = stage if group=='road' else study/group
        surface(folder/(layer+'.npz'),stage/(layer+'.hkm'),size)


if __name__=='__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('study',type=Path)
    cli.add_argument('stage',type=Path)
    cli.add_argument('layers',nargs='+')
    opt=cli.parse_args()
    export(opt.study,opt.stage,opt.layers)
