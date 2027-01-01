"""Compare the 125 mm concrete profile to the as-built triangles below it.
Integrate over projected area, rather than counting vertices or treating the
paint mesh's separate 18 mm clearance test as the height of this concrete.
"""
from pathlib import Path
import sys
import json
import numpy as np
import shapely as sh
from mesh_audit import planes
from surface import packet, identity


def cut_area(vertices, heights, limit):
    # Every footprint is an intersection of two triangles. The difference
    # between their elevations is affine on that convex polygon.
    points = []
    for index, end in enumerate(vertices):
        a, b = heights[index-1], heights[index]
        if (a > limit) != (b > limit):
            points.append(vertices[index-1]+(end-vertices[index-1])*((limit-a)/(b-a)))
        if b > limit:
            points.append(end)
    if len(points) < 3:
        return 0.
    x, z = (np.array(points) - points[0]).T
    return abs(x @ np.roll(z, 1) - z @ np.roll(x, 1)) * .5


def check(source):
    triangles, kind, _ = packet(source)
    tag = identity(triangles, kind)
    concrete = triangles[kind == 9].astype('f8')
    ground = triangles[np.isin(kind, [5, 3, 1, 0])].astype('f8')
    n = np.cross(concrete[:, 2]-concrete[:, 0], concrete[:, 1]-concrete[:, 0])
    tops = concrete[n[:, 1] / np.linalg.norm(n, axis=1) > .96]
    road = sh.polygons(sh.linearrings(ground[:, :, [0, 2]]))
    kerb = sh.polygons(sh.linearrings(tops[:, :, [0, 2]]))
    i, j = sh.STRtree(road).query(kerb, predicate='intersects')
    parts = sh.intersection(kerb[i], road[j])
    area = sh.area(kerb).sum()
    assert abs(sh.area(parts).sum() - area) < .00001
    p, k = sh.get_coordinates(parts, return_index=True)
    mm = (planes(tops, i[k], p) - planes(ground, j[k], p)) * 1000
    assert len(mm) == 3035
    output = dict(triangle_sha256=tag, top_projected_area_m2=float(area), faces=len(kerb),
                  highest_xz=p[mm.argmax()].tolist(), peak_mm=float(mm.max()), over_mm={})
    for level in [100, 130, 140, 150, 175, 180, 200]:
        above = sum(cut_area(p[k == part], mm[k == part], level)
                    for part in np.where(sh.area(parts) > 1.e-11)[0])
        output['over_mm'][level] = dict(m2=float(above), percent=float(100*above/area))
    assert abs(output['over_mm'][100]['m2'] - area) < .00001
    assert output['over_mm'][200]['m2'] == 0
    return output


if __name__ == '__main__':
    data = check(Path(sys.argv[1]))
    with Path(sys.argv[2]).open('x') as out:
        out.write(json.dumps(data,indent=2)+'\n')
    print(data)
