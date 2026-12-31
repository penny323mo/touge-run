"""Check a generated C1 lap and optionally write a machine-readable evidence receipt."""
import argparse
import hashlib
import json
import math
from collections import Counter
from pathlib import Path

from profile_c1 import COUNT, DATA, LENGTH, build, metres, read_rows, weighted_smooth


def require(ok, message):
    if not ok:
        raise ValueError(message)


def quantile(values, fraction):
    ordered = sorted(values)
    i = (len(ordered)-1)*fraction
    a = int(i)
    return ordered[a] + (ordered[min(a+1, len(ordered)-1)]-ordered[a])*(i-a)


def residuals(values):
    return dict(n=len(values), median_m=round(quantile(values, .5), 4),
                p95_m=round(quantile(values, .95), 4), max_m=round(max(values), 4))


def withheld(centre, obs):
    # Omit 30 m blocks on uninterrupted laser runs. Score only the middle 6 m.
    # The nearest retained fitting window is over 8.5 m away, so no raw return
    # can contribute to both the withheld and retained local planes.
    mask, test = set(), []
    for i in range(25, COUNT-9, 50):
        indices = range(i-7, i+8)
        if all(obs[k]["lp_mm"] for k in range(i-9, i+10)):
            mask.update(indices)
            test.extend([i-1, i, i+1])
    trial = build(centre, exclude=mask)
    errors = [abs(float(trial[i]["y_m"]) - metres(obs[i]["lp_mm"])) for i in test]
    return dict(blocks=len(mask)//15, **residuals(errors))


def verify(centre, output):
    generated = read_rows(output)
    require(generated == build(centre), "Export does not match a fresh offline rebuild")
    obs = read_rows(DATA/"observations.csv")
    require(len(generated) == COUNT+1, "Missing lap seam")
    rows = generated[:-1]
    require(generated[-1] == dict(rows[0], s_m=f"{LENGTH:.5f}"), "Seam mismatch")
    s, y, grade = [[float(r[k]) for r in generated] for k in ("s_m", "y_m", "grade")]
    require(all(math.isfinite(n) for n in s+y+grade), "Non-finite road geometry")
    require(all(1.999 < b-a < 2.001 for a, b in zip(s, s[1:])), "Irregular chainage")
    jumps = [abs(g-h) for g, h in zip(grade, grade[1:])]
    require(max(jumps) < .004, "Grade change >0.4 percentage points per 2 m")
    require(max(map(abs, grade)) < .075, "Grade exceeds 7.5%")
    tangent_error = max(abs((y[i+1]-y[i])/(s[i+1]-s[i]) - .5*(grade[i]+grade[i+1]))
                        for i in range(COUNT))
    require(tangent_error < .0003, "Height/grade disagreement at sampled surface")
    require(abs(grade[0]-grade[-2]) < .001, "Grade discontinuity across seam")
    require(-.075 < min(grade) < -.07 and .055 < max(grade) < .065,
            "Lost the measured descent to Takaracho or climb out of Kasumigaseki")
    # A constant offset leaves the periodic curvature penalty unchanged.
    flat = weighted_smooth([17.4]*16, [0., 0., 1., 1.]*4)
    require(max(abs(v-17.4) for v in flat) < 1e-9, "Periodic solver constant reproduction")
    laser_fit, deck, measured_gaps, upper_gaps = [], [], [], []
    for i, (r, src) in enumerate(zip(rows, obs)):
        require(bool(src["lp_mm"]) == r["source"].startswith("laser"), "Source mask drift")
        if src["lp_mm"]:
            laser_fit.append(abs(y[i]-metres(src["lp_mm"])))
        if r["source"] == "laser" and r["kind"] == "deck" and src["floor_mm"]:
            deck.append(min(abs(y[i]-metres(x)) for x in src["floor_mm"].split("|")))
        if r["upper_y_m"]:
            upper_gaps.append(float(r["upper_y_m"])-y[i])
        if r["estimated_clearance_m"]:
            require(r["upper_y_m"] and src["soffit_mm"] and r["kind"] != "tunnel",
                    "Uncorroborated headroom")
            measured_gaps.append(float(r["estimated_clearance_m"]))
    require(min(upper_gaps) > 5., "Selected the wrong level at a crossing")
    require(min(measured_gaps) > 4.5, "Implausible mapped bridge underside")
    require(len(laser_fit) >= 5000 and quantile(laser_fit, .95) < .05,
            "Profile loses too much support from selected laser planes")
    blind = withheld(centre, obs)
    require(blind["blocks"] >= 80 and blind["p95_m"] < .15, "Masked surface check failed")
    for station, kind, lo, hi in [
        (0, "deck", 12.8, 13.1), (1500, "deck", 13., 14.5),
        (2400, "tunnel", 16., 19.), (3020, "deck", 20., 23.),
        (4050, "tunnel", -1., 5.), (5306, "tunnel", 9.7, 9.9),
        (6560, "tunnel", 10., 12.), (9780, "deck", 8., 9.),
        (11360, "tunnel", -3., -1.), (12040, "tunnel", -11., -7.),
        (12300, "cutting", -3., 0.), (12460, "deck", 6., 8.)]:
        i = round(station*COUNT/LENGTH)
        require(rows[i]["kind"] == kind and lo < y[i] < hi, f"Level regression at {station}")
    for station, target in [(5106.23, 12.903), (5330.23, 9.435), (5379.28, 8.927)]:
        i = round(station*COUNT/LENGTH)
        require(abs(y[i]-target) < .08, f"Missed theatre drawing at {station}")
    ranges = []
    for i in range(COUNT):
        if rows[i]["confidence"] != "low":
            continue
        if not ranges or ranges[-1][1] != s[i]:
            ranges.append([s[i], s[i+1]])
        else:
            ranges[-1][1] = s[i+1]
    return dict(
        sha256=hashlib.sha256(output.read_bytes()).hexdigest(),
        total_rows=COUNT+1, cycle_m=LENGTH, min_tp_m=min(y), max_tp_m=max(y),
        highest_at_m=s[y.index(max(y))], lowest_at_m=s[y.index(min(y))],
        min_grade=min(grade), max_grade=max(grade), max_grade_step=round(max(jumps), 7),
        max_segment_grade_error=round(tangent_error, 7),
        surface_length_m=round(sum(math.dist((float(a["e"]), float(a["n"]), float(a["y_m"])),
                                             (float(b["e"]), float(b["n"]), float(b["y_m"])))
                                   for a, b in zip(generated, generated[1:])), 4),
        selected_laser_residual=residuals(laser_fit), held_out_laser=blind,
        plateau_deck_difference=residuals(deck),
        overlying_surface_count=len(upper_gaps), min_separation_m=round(min(upper_gaps), 4),
        known_soffit_count=len(measured_gaps), min_estimated_clearance_m=min(measured_gaps),
        counts={k: dict(Counter(r[k] for r in rows)) for k in ("kind", "source", "confidence")},
        low_confidence_intervals_m=ranges)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("centre", type=Path)
    ap.add_argument("profile", type=Path)
    ap.add_argument("--report", type=Path)
    args = ap.parse_args()
    receipt = json.dumps(verify(args.centre, args.profile), indent=2) + "\n"
    if args.report:
        args.report.write_text(receipt, encoding="utf8")
    print(receipt, end="")
