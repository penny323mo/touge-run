"""Build the clockwise C1 road elevation from compact, aligned survey observations.

Python standard library only. No downloads, point clouds or geospatial libraries
are used to build a lap. Distances are horizontal chainages along the alignment.
"""
import argparse
import bisect
import csv
import hashlib
from pathlib import Path

DATA = Path(__file__).resolve().parent / "data"
ALIGNMENT = "f486ca1b214ab9acecb565fc7cc974b211b513b634b2fad42a1aa31c1dddff08"
COUNT = 6923
LENGTH = 13846.59317

# Camera/road environment transitions, not asset-maintenance section lengths.
# Landings identified in the lower surface can differ from the map of the upper level.
KINDS = (
    (0, "deck"), (2090, "surface"), (2110, "cutting"),
    (2290, "tunnel"), (2652, "cutting"), (2696, "surface"), (2720, "deck"),
    (3624, "surface"), (3670, "cutting"), (3754, "tunnel"),
    (4535, "cutting"), (4845, "tunnel"), (6011, "surface"), (6015, "deck"),
    (6422, "cutting"), (6485, "tunnel"), (6643, "cutting"),
    (6824, "deck"), (9858, "cutting"), (11301, "tunnel"), (11402, "cutting"),
    (11970, "tunnel"), (12256, "cutting"), (12376, "surface"), (12416, "deck"),
)
COLUMNS = ("s_m", "e", "n", "y_m", "grade", "kind", "source", "confidence",
           "estimated_clearance_m", "cover", "upper_y_m", "terrain_m")


def kind_at(s):
    return KINDS[bisect.bisect_right(KINDS, (s, "z")) - 1][1]


def weighted_smooth(values, weights, stiffness=625.0):
    """Cyclic least squares, penalising second differences, with two seam rows.

    First factor the non-wrapping pentadiagonal system as LDLᵀ. Add the two
    corner stencils by a 2x2 Woodbury update. Missing samples have zero weight.
    A whole lap costs O(n) storage/time. No end padding or seam crossfade.
    """
    n = len(values)
    if n < 5 or len(weights) != n or sum(w > 0 for w in weights) < 2:
        raise ValueError("Need a closed curve and at least two observations")
    d = [0.] * n
    l1 = [0.] * n
    l2 = [0.] * n
    for i, weight in enumerate(weights):
        k = min(i, n - 1 - i)
        d[i] = weight + (1 if k == 0 else 5 if k == 1 else 6) * stiffness
        if i >= 2:
            l2[i] = stiffness / d[i-2]
            d[i] -= l2[i] ** 2 * d[i-2]
        if i:
            b = (-2 if i in (1, n-1) else -4) * stiffness
            l1[i] = (b - l2[i] * l1[i-1] * d[i-2]) / d[i-1]
            d[i] -= l1[i] ** 2 * d[i-1]

    def solve(t):
        for i in range(n):
            t[i] -= l1[i] * t[i-1] + l2[i] * t[i-2]
        for i in reversed(range(n)):
            t[i] /= d[i]
            if i+1 < n:
                t[i] -= l1[i+1] * t[i+1]
            if i+2 < n:
                t[i] -= l2[i+2] * t[i+2]
        return t

    def seam(z):
        return z[-1] - 2*z[0] + z[1], z[-2] - 2*z[-1] + z[0]

    fit = solve([v*w for v, w in zip(values, weights)])
    u = solve([-2., 1.] + [0.] * (n-3) + [1.])
    v = solve([1.] + [0.] * (n-3) + [1., -2.])
    a, c = seam(u)
    b, d2 = seam(v)
    a += 1 / stiffness
    d2 += 1 / stiffness
    det = a*d2 - b*c
    r, t = seam(fit)
    x = (d2*r - b*t) / det
    y = (a*t - c*r) / det
    return [f - x*p - y*q for f, p, q in zip(fit, u, v)]


def design_height(s):
    """Only provide constraints where no carriageway laser returns exist."""
    if 3764 < s < 4534:
        # Kasumigaseki. Blend surveyed approach grades into the interior
        # chord. Surveyed ends do not constrain the hidden vertical curves.
        length = 4534 - 3764
        ramp = .30 * length
        x = s - 3764
        start, end = 7.18, 5.47
        g0, g1 = -.027, .052
        mid = (end - start - .5*ramp*(g0+g1)) / (length-ramp)
        if x < ramp:
            return start + g0*x + (mid-g0)*x*x/(2*ramp), "portal_blend", .4
        if x > length-ramp:
            dx = x-length
            return end + g1*dx + (g1-mid)*dx*dx/(2*ramp), "portal_blend", .4
        return start + .5*ramp*(g0-mid) + mid*x, "portal_blend", .4

    # Attach drawing No.10 to the intersection of its section line with the
    # measured alignment. Drawing stations increase opposite to this lap.
    ref = 5306.22731
    p20, p8, p6 = ref-200, ref+24, ref+73.05
    if not 4846 < s < 6011:
        return None
    if s < p20:
        t = (s-4846)/(p20-4846)
        y = 9.58 + (12.903-9.58)*(3-2*t)*t*t
        y += (p20-4846)*t*(1-t)*(-.022*(1-t) + .01548*t)
        return y, "portal_blend", .4
    if s <= p8:
        return 9.435 + .01548*(p8-s), "theatre_section", 1.
    if s <= p6:
        return 9.435 + .01035*(p8-s), "theatre_section", 1.

    # Hitachi's 1965 diagram, lower B alignment. Only the gradients and
    # intermediate lengths are retained. Fit the two end runs to the portal.
    y0, y1, end = 8.927, 15.51, 6011
    g0, g1 = .002, .059
    core = ((210., .02513), (60., -.00682), (119., -.00174))
    remain = end - p6 - sum(length for length, _ in core)
    last = (y1-y0-g0*remain-sum(length*g for length, g in core))/(g1-g0)
    x, y = s-p6, y0
    for length, slope in ((remain-last, g0), *core, (last, g1)):
        y += slope * min(length, x)
        x -= length
        if x <= 0:
            break
    return y, "historical_grade", .5


def distance_to_observation(used):
    n = len(used)
    dist = [n] * n
    for direction in (1, -1):
        steps = n
        for j in range(2*n):
            i = (j*direction) % n
            steps = 0 if used[i] else steps + 1
            dist[i] = min(dist[i], steps)
    return dist


def read_rows(path):
    with path.open(encoding="utf8", newline="") as f:
        return list(csv.DictReader(f))


def metres(val):
    return float(val)*.001 if val else None


def build(centre, observations=DATA/"observations.csv", *, exclude=frozenset()):
    if hashlib.sha256(centre.read_bytes()).hexdigest() != ALIGNMENT:
        raise ValueError("Elevation is bound to the original C1 alignment. Re-extract before changing it.")
    line = read_rows(centre)
    obs = read_rows(observations)
    n = len(obs)
    if n != COUNT or len(line) != COUNT+1 or float(line[-1]["s_m"]) != LENGTH:
        raise ValueError("Unexpected centreline shape or source record count")
    values, weights, sources = [], [], []
    ds = LENGTH / n
    for i, row in enumerate(obs):
        if int(row["i"]) != i:
            raise ValueError(f"Out-of-order source at {i}")
        s = float(line[i]["s_m"])
        if i in exclude:
            val, source, weight = 0., "interpolated", 0.
        elif row["lp_mm"]:
            val = metres(row["lp_mm"])
            lower = row["layer"] == "LOW"
            source = "laser_lower" if lower else "laser"
            weight = .7 if lower else 1.
        else:
            val, source, weight = design_height(s) or (0., "interpolated", 0.)
        values.append(val)
        sources.append(source)
        weights.append(weight)
    laser = [k.startswith("laser") for k in sources]
    distance = distance_to_observation(laser)
    y = weighted_smooth(values, weights)
    # Reweight large residuals from passing vehicles, deck edges and mixed returns.
    for _ in range(2):
        robust = [w*min(1., .12/max(.0001, abs(u-v))) if lp else w
                  for u, v, w, lp in zip(y, values, weights, laser)]
        y = weighted_smooth(values, robust)
    result = []
    for i in range(n):
        station = line[i]
        s, h, rec = float(station["s_m"]), y[i], obs[i]
        grade = (y[(i+1)%n] - y[i-1])/(2*ds)
        kind = kind_at(s)
        source = sources[i]
        upper = metres(rec["upper_mm"])
        if upper is not None and upper < h+3.:
            upper = None
        # A PLATEAU underside can belong to our own deck, or to a road
        # even higher than the structure we are actually passing under.
        # Require a separate higher return agreeing with a mapped floor.
        clearance = None
        cover = ""
        if kind == "tunnel":
            cover = "enclosed"
        elif upper is not None:
            cover = "stacked" if 1445 <= s <= 3105 or 4803 <= s <= 4845 else "overpass"
            floors = [metres(x) for x in rec["floor_mm"].split("|") if x]
            soffits = [metres(x) for x in rec["soffit_mm"].split("|") if x]
            gaps = [c - h for f in floors for c in soffits
                    if abs(f-upper) < 1.0 and .25 <= f-c <= 3.5 and c-h >= 3.5]
            if gaps:
                clearance = min(gaps)
        if source == "laser" and abs(h-values[i]) <= .16:
            confidence = "high"
        elif source == "theatre_section" or distance[i]*ds <= 20:
            confidence = "medium"
        else:
            confidence = "low"
        result.append(dict(
            s_m=station["s_m"], e=station["e"], n=station["n"], y_m=f"{h:.4f}",
            grade=f"{grade:.7f}", kind=kind, source=source, confidence=confidence,
            estimated_clearance_m="" if clearance is None else f"{clearance:.2f}",
            cover=cover, upper_y_m="" if upper is None else f"{upper:.3f}",
            terrain_m="" if not rec["terrain_mm"] else f"{metres(rec['terrain_mm']):.2f}"))
    result.append(dict(result[0], s_m=line[-1]["s_m"]))
    return result


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("centre", type=Path)
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    rows = build(args.centre)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", encoding="utf8", newline="") as f:
        out = csv.DictWriter(f, fieldnames=COLUMNS, lineterminator="\n")
        out.writeheader()
        out.writerows(rows)
    print(f"{len(rows)} stations, closed at {LENGTH:.3f} m")


if __name__ == "__main__":
    main()
