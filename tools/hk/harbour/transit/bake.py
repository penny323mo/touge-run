"""Align the vehicle on the measured carriageway and fit its sun/ambient receiver."""
import argparse
from math import cos, sin
import sys
from pathlib import Path

import numpy as np
import shapely as sh

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / "walk"), str(HERE.parent), str(HERE.parent.parent)]
from audit import Survey
from mesh import Surface
import cells
import body

# 2 m west of the 506 m survey station, facing the Star Ferry. Driver's
# right faces the circuit. The kerb and white line are NOT exactly parallel.
AXLE_X = 1.03
PITCH = .092


def fit():
    survey = Survey({"body": [(458., 3., -193.), (498., 9., -151.)]})
    yaw = -survey.samples[253][4]
    origin = np.array(survey.xz(253, 22.37)) - 2.*np.array((sin(yaw), -cos(yaw)))
    a = yaw - PITCH
    directions = np.array([[-cos(a), -sin(a)], [sin(a), -cos(a)]])
    supports = np.array([(x, z) for x in (-AXLE_X,AXLE_X) for z in body.AXLES])
    terrain = [survey.foot(*p) for p in origin + supports @ directions]
    assert all(k == 5 for k, _ in terrain)
    target = np.array([y for _,y in terrain])
    design = np.column_stack((np.ones(len(supports)), supports))
    plane = np.linalg.lstsq(design, target, rcond=None)[0]
    residual = np.max(np.abs(target - design@plane))
    assert residual < .005
    print("origin XZ", origin.round(5), "slope Y,X,Z", plane.round(7), "axle fit mm", round(1000*residual,3))
    return survey, origin, directions, plane


def vehicle(origin, axes, plane):
    arrays = body.build()
    p = arrays["p"]
    # Placement follows the plane of best fit through the six contact patches.
    pos = np.array([origin[0], plane[0], origin[1]])
    transform = np.array([[axes[0,0],plane[1],axes[0,1]], [0.,1.,0.], [axes[1,0],plane[2],axes[1,1]]])
    arrays["p"] = (p @ transform + pos).astype(np.float32)
    normal = arrays["n"] @ np.linalg.inv(transform).T
    arrays["n"] = (normal / np.linalg.norm(normal,axis=1,keepdims=True)).astype(np.float32)
    # Keep local height and length for the swept window, louvres and saloon.
    arrays["uv"] = p[:,[2,1]].copy()
    return arrays


def receiver(survey, origin, axes):
    # Clip the actual road and footway triangles. An inclined plane alone
    # already misses the tarmac by 10 cm near the nose at a low sun angle.
    panel = Surface()
    clip = sh.box(-4.75,-13.,8.,13.)
    seen = set()
    for faces in survey.deck.values():
        for k,face in faces:
            if k not in (3,5) or face in seen:
                continue
            seen.add(face)
            vertices = np.array(face)
            points = (vertices[:,[0,2]] - origin) @ axes.T
            polygon = sh.Polygon(points)
            if polygon.area < .0001 or not polygon.intersects(clip):
                continue
            part = polygon.intersection(clip)
            if part.area < .0001:
                continue
            uv = np.array(part.exterior.coords[:-1])
            coefficients = np.linalg.solve(np.column_stack((points,np.ones(3))),vertices[:,1])
            xz = uv @ axes + origin
            y = uv @ coefficients[:2] + coefficients[2] + .012
            p = np.column_stack((xz[:,0],y,xz[:,1]))
            order = [(0,i,i+1) for i in range(1,len(p)-1)]
            panel.triangles(p[order],"ffffff",0,uv[order])
    return panel.arrays()


def run(output):
    output.mkdir(parents=True, exist_ok=True)
    survey, origin, axes, plane = fit()
    for layer,arrays in (("sightseeing",vehicle(origin,axes,plane)),
                         ("standing_shadow",receiver(survey,origin,axes))):
        path = output/(layer+".npz")
        np.savez(path, **arrays)
        cells.surface(path,output/(layer+".hkm"),1024)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    run(parser.parse_args().output)
