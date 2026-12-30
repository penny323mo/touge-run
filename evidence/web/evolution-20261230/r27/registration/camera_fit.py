"""Reproject nine Hotel Presidente controls and four independent Seng Vo points.

Run python3 -B camera_fit.py > camera_fit.json with NumPy installed.
Data are in metres and 960 × 720 reference pixels. No images are written or read.
"""
import json
from math import atan, cos, degrees, hypot, radians, sin, tan

import numpy as np

# C27 packed mesh coordinates. Each row is X, Y, Z, photo u, photo v,
# relative tolerance (px). The last three positions meet the dark lobby.
NAMES = ["roof_w", "roof_e", "roof_return", "coping_w", "coping_e",
         "coping_return", "soffit_w_inferred", "soffit_e", "soffit_return"]
HOTEL = np.array([
    [-512.6592, 79.90, -308.6043, 378, 159, 4],
    [-476.1733, 79.90, -308.7557, 586,  77, 4],
    [-476.4139, 79.90, -329.3625, 633, 147, 6],
    [-517.3893, 22.15, -301.2901, 270, 476, 4],
    [-471.3273, 22.15, -301.4299, 574, 448, 4],
    [-471.7742, 22.15, -336.7325, 665, 487, 7],
    [-517.1680,  9.95, -301.5120, 272, 553, 5],
    [-471.5522,  9.95, -301.6520, 575, 554, 4],
    [-471.9918,  9.95, -336.5079, 666, 568, 8],
])
# The first is an approximate silhouette correspondence. The real parapet
# steps, while the model's upper edge is straight. The sign points use the
# middle of each vertical edge on the front face, not the text bounds.
HOLD_NAMES = ["west_parapet", "west_shop_lintel", "fascia_w", "fascia_e"]
HOUSING = np.array([
    [-458.91000, 64.4200, -305.3200, 662, 110],
    [-458.91000,  7.3200, -305.3200, 694, 594],
    [-457.57687, 10.6405, -304.5654, 712, 554],
    [-442.31708, 10.6405, -304.6276, 921, 555],
])
# An independent check of roll from vertical edges in the hotel only.
# Recorded as y0, x0, y1, x1 after dividing the original coordinates by 4.25.
LINES = np.array([[176, 388, 464, 359.75], [123, 583, 446, 588.25],
                  [218, 398.5, 456, 377.5], [194, 545, 444, 544]])
# The render receipts use three decimal places, including the final target.
# Store the exact requested poses as well as a fresh fit to avoid silently
# measuring the unrounded optimizer output in place of the rendered camera.
SHOTS = {
    "fit": ([-438.804, 4.571, -228.887], [-484.296, 33.990, -300.755], 53.198, 2.303),
    "zero": ([-437.465, 4.670, -223.674], [-481.937, 32.849, -296.669], 51.503, 0.000),
    "fit2": ([-444.912, 5.253, -246.000], [-492.867, 38.892, -314.328], 60.552, 3.559),
    "fit3": ([-447.797, 5.810, -254.000], [-497.156, 41.621, -320.191], 64.654, 3.823),
    "fit4": ([-442.737, 4.160, -240.000], [-489.594, 36.907, -309.513], 57.527, 2.651),
}


def axes(params):
    yaw, pitch, roll = map(radians, params[3:6])
    right = np.array([cos(yaw), 0, -sin(yaw)])
    front = np.array([-sin(yaw)*cos(pitch), sin(pitch), -cos(yaw)*cos(pitch)])
    up = np.cross(right, front)
    return (right*cos(roll) + up*sin(roll), up*cos(roll) - right*sin(roll), front)


def project(params, points):
    right, up, front = axes(params)
    xyz = points[:, :3] - params[:3]
    z = xyz @ front
    if np.any(z <= 0):
        raise ValueError("point behind camera")
    focal = 360 / tan(radians(params[6])/2)
    return (xyz @ np.stack([right, -up]).T) / z[:, None] * focal + [480, 360]


def solve(fun, initial):
    """Gauss-Newton with a halving line search and numerical Jacobian."""
    x = np.array(initial, dtype=float)
    for _ in range(40):
        residual = fun(x)
        jac = np.stack([(fun(x+d)-residual)/1e-5 for d in np.eye(len(x))*1e-5], 1)
        delta = np.linalg.lstsq(jac, -residual, rcond=None)[0]
        for i in range(12):
            y = x + delta * 2.0**(-i)
            if np.linalg.norm(fun(y)) <= np.linalg.norm(residual):
                break
        else:
            break
        x = y
        if np.linalg.norm(delta) < 1e-6:
            break
    return x


def fit(name, controls=HOTEL):
    # These reproduce the three successive trial settings. Heights are
    # absolute Y. The last trial fixes Z to an unobstructed point on the
    # west walk and favours a 1.60 m eye over its measured Y=2.54 surface.
    if name in ("fit", "zero"):
        start = [-454, 4.8, -230, 26, 20, 0, 54]
        priors = [(1, 4.8, .6), (5, 0, .5 if name == "fit" else .01), (6, 54, 8)]
    elif name in ("fit2", "fit3"):
        z = -246 if name == "fit2" else -254
        start = [-450, 4.8, z, 30, 24, 2, 62]
        priors = [(1, 4.8, .45), (5, 2, .6), (6, 58.9, 5), (2, z, .0001)]
    else:
        assert name == "fit4"
        start = [-444, 4.14, -240, 33, 21, 2, 59]
        priors = [(1, 4.14, .10), (5, 2.1, .24), (6, 58.9, 2), (2, -240, .0001)]

    def loss(x):
        r = (project(x, controls)-controls[:, 3:5])/controls[:, 5:6]
        return np.r_[r.ravel(), [(x[i]-mean)/spread for i, mean, spread in priors]]

    return solve(loss, start)


def camera(shot):
    eye, target, vfov, roll = shot
    f = np.subtract(target, eye)
    yaw = np.arctan2(-f[0], -f[2])
    pitch = np.arctan2(f[1], hypot(f[0], f[2]))
    return np.r_[eye, degrees(yaw), degrees(pitch), roll, vfov]


def spans(uv):
    roof = uv[1, 0] - uv[0, 0]
    front = uv[4, 0] - uv[3, 0]
    side = uv[5, 0] - uv[4, 0]
    depth = uv[7, 1] - uv[4, 1]
    return {"roof_dx": roof, "coping_dx": front, "coping_return_dx": side,
            "podium_e_dy": depth, "roof_over_coping_dx": roof/front,
            "return_over_coping_dx": side/front, "podium_over_roof_to_soffit_dy": depth/(uv[7, 1]-uv[1, 1])}


def housing_spans(uv):
    return {"west_wall_dy": uv[1, 1]-uv[0, 1], "fascia_dx": uv[3, 0]-uv[2, 0]}


def errors(uv, observed):
    delta = uv-observed
    norm = np.linalg.norm(delta, axis=1)
    return {"uv": uv, "du_dv": delta, "radial_rms_px": np.sqrt(np.mean(norm**2)),
            "radial_max_px": np.max(norm)}


def reference_roll(lines):
    slope = (lines[:, 3]-lines[:, 1])/(lines[:, 2]-lines[:, 0])
    lhs = np.stack([np.ones(len(lines)), -slope], 1)
    vx, vy = np.linalg.lstsq(lhs, lines[:, 1]-slope*lines[:, 0], rcond=None)[0]
    return {"vertical_vanishing_point": [vx, vy], "roll_deg": degrees(atan((vx-480)/(360-vy)))}


def estimate(name):
    shot = SHOTS[name]
    eye, target, fov, roll = shot
    x = camera(shot)
    fitted = fit(name)
    fitted_target = fitted[:3] + axes(fitted)[2]*90
    assert np.max(np.abs(fitted_target-target)) < .001
    assert np.max(np.abs(fitted[:3]-eye)) < .001
    assert abs(fitted[6]-fov) < .001 and abs(fitted[5]-roll) < .003
    uv, hold = project(x, HOTEL), project(x, HOUSING)
    return {"eye": eye, "target": target, "vertical_fov_deg": fov, "local_z_roll_deg": roll,
            "unrounded_fit_xyz_yaw_pitch_roll_vfov": fitted,
            "hotel": {**errors(uv, HOTEL[:, 3:5]), **spans(uv)},
            "housing_held_out": {**errors(hold, HOUSING[:, 3:5]), **housing_spans(hold)}}


def local_scale(params):
    # Derivative of the unmodified pinhole projection at a fixed pose.
    right, up, front = axes(params)
    focal = 360/tan(radians(params[6])/2)
    xy = np.stack([right, -up])
    result = {}
    for name, point in zip(NAMES, HOTEL):
        v = point[:3]-params[:3]
        depth = v @ front
        result[name] = focal/depth*(xy-np.outer(xy @ v/depth, front))
    return result


def sensitivity():
    # Discard both shadowed return soffit and the tree-obscured west soffit,
    # then repeat with each hotel control left out separately. No dwelling
    # coordinates enter any camera fit.
    samples = []
    for drop in [[6, 8]] + [[i] for i in range(len(HOTEL))]:
        x = fit("fit4", np.delete(HOTEL, drop, axis=0))
        uv = project(x, HOTEL)
        samples.append({"drop": [NAMES[i] for i in drop], "pose": x,
                        **spans(uv), "housing": housing_spans(project(x, HOUSING))})
    return samples


def rounded(x):
    if isinstance(x, dict):
        return {key: rounded(v) for key, v in x.items()}
    if isinstance(x, (list, tuple, np.ndarray)):
        return [rounded(v) for v in x]
    return round(float(x), 5) if isinstance(x, (float, np.floating)) else x


def report():
    r = reference_roll(LINES)
    # In a 4:3 frame the vertical sensor span is 3/5 of the diagonal.
    effective_height = .6*hypot(36, 24)
    fov_23 = degrees(2*atan(effective_height/(2*23)))
    data = {
        "units": "world m, angular deg, image px at 960x720. Multiply pixels by 5/3 for 1600x1200.",
        "photo": {"name": "p02-detail.jpg", "size": [4080, 3060],
                  "sha256": "fbe9eace48560395be94bc0987ed03f0abcafd805a69b65de5db251c7b56909b",
                  "focal_mm": 6.14, "equivalent_mm": 23, "indicative_vertical_fov_deg": fov_23,
                  "hotel_vertical_lines_yx_yx": LINES, **r},
        "controls_xyz_uv_weight_scale": dict(zip(NAMES, HOTEL)),
        "housing_check_xyz_uv": dict(zip(HOLD_NAMES, HOUSING)),
        "photo_hotel": spans(HOTEL[:, 3:5]), "photo_housing": housing_spans(HOUSING[:, 3:5]),
        "trials": {name: estimate(name) for name in SHOTS},
        "fit4_sensitivity": sensitivity(),
        "fit4_local_derivatives_uv_per_xyz_m": local_scale(camera(SHOTS["fit4"])),
        "fit4_render_1600x1200": {
            "name": "day-plaza.png",
            "sha256": "14542b148e7a573ac24ad4e64701f98c3675a1142058f82fc46804c8bc04468e",
            "predicted_hotel_uv": project(camera(SHOTS["fit4"]), HOTEL)*(5/3),
            "predicted_housing_uv": project(camera(SHOTS["fit4"]), HOUSING)*(5/3),
        },
    }
    return rounded(data)


if __name__ == "__main__":
    print(json.dumps(report(), ensure_ascii=False, indent=2, allow_nan=False))
