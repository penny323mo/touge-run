"""Independent 16 mm photo check. Imports only the mesh points and camera math.
Run python3 -B wide_fit.py > wide_fit.json in the camera_fit.py directory.
No image resampling, game assets or output pixels are modified.
"""
import json
from math import atan, degrees, hypot

import numpy as np
from camera_fit import (HOTEL, NAMES, HOUSING, HOLD_NAMES, axes, camera, errors,
                        local_scale, project, reference_roll, rounded, solve, spans)

# All observations below are coordinates in the original 3280 by 2464 photo.
# Use the same mesh correspondences as photo 02, with entirely new image points.
UV = np.array([[794, 308], [1378, 203], [1483, 405],
               [485, 1165], [1311, 1120], [1502, 1210],
               [486, 1369], [1304, 1353], [1502, 1380]])
SV = np.array([[1553, 333], [1554, 1420], [1592, 1342], [1956, 1333]])
LINES = np.array([[376, 814, 1131, 751.8], [478, 861.8, 1124, 809.8],
                  [414, 1360.5, 1112, 1342.8]])
TOL = np.array([3, 3, 4, 3, 3, 5, 7, 3, 6])
CENTRE = np.array([480., 360.])
SHOTS = {
    "wide": ([-442.863, 4.131, -239.116], [-461.269, 20.450, -325.689], 79.197, .509),
    "podium": ([-443.184, 4.150, -232.215], [-458.402, 18.322, -319.780], 77.043, -.982),
}


def frame(raw):
    # Scale both axes equally and reference coordinates to the centred 4:3
    # frame. Original height has four more rows than a 3280 by 2460 frame.
    return (raw - [1640, 1232])*(960/3280) + CENTRE


def radial(uv, k):
    offset = uv-CENTRE
    return uv + offset*k*np.sum((offset/600)**2, axis=1)[:, None]


def inverse_radial(uv, k):
    est = uv.copy()
    for _ in range(12):
        est = CENTRE + (uv-CENTRE)/(1+k*np.sum(((est-CENTRE)/600)**2, axis=1))[:, None]
    assert np.max(np.abs(radial(est, k)-uv)) < 1e-5
    return est


def estimate(start, k=0., roll_sd=.65, focal_sd=3.):
    obs = frame(UV)
    # New initialization and independent solve, with no position constraint
    # from the 23 mm result. The soft Y prior is the measured walk + 1.60 m.
    def objective(x):
        diff = (radial(project(x, HOTEL), k) - obs)/TOL[:, None]
        return np.r_[diff[start:].ravel(), (x[1]-4.14)/.14,
                     (x[5]+.5)/roll_sd, (x[6]-78.15)/focal_sd]

    return solve(objective, [-442.5, 4.14, -240., 12., 10., -.5, 78.15])


def trial(name, start):
    eye, aim, fov, roll = SHOTS[name]
    fitted = estimate(start)
    assert np.max(np.abs(fitted[:3]+axes(fitted)[2]*90-aim)) < .001
    assert np.max(np.abs(fitted[:3]-eye)) < .001
    assert np.max(np.abs(fitted[5:]-[roll, fov])) < .001
    x = camera(SHOTS[name])
    hotel = project(x, HOTEL)
    held = project(x, HOUSING)
    return {
        "eye": eye, "target": aim, "vertical_fov_deg": fov, "local_z_roll_deg": roll,
        "unrounded_fit_xyz_yaw_pitch_roll_vfov": fitted,
        "fitted_controls": NAMES[start:],
        "selected_rms": errors(hotel[start:], frame(UV)[start:])["radial_rms_px"],
        "all_hotel": {**errors(hotel, frame(UV)), **spans(hotel)},
        "roof_3pt_rms": errors(hotel[:3], frame(UV)[:3])["radial_rms_px"],
        "housing_held_out": errors(held, frame(SV)),
        "roof_du_dv_per_xyz_m": {key: v for key,v in local_scale(x).items() if key in NAMES[:2]},
        "predicted_hotel_uv_1600x1200": hotel*(5/3),
        "predicted_housing_uv_1600x1200": held*(5/3),
    }


def stress(start, k=0., roll_sd=.65, focal_sd=3.):
    x = estimate(start, k, roll_sd, focal_sd)
    uv = project(x, HOTEL)
    projected = radial(uv, k)
    return {"k_at_600_px": k, "roll_prior_sd_deg": roll_sd,
            "fov_prior_sd_deg": focal_sd, "pose": x,
            "undistorted_photo_ratio": spans(inverse_radial(frame(UV), k))["roof_over_coping_dx"],
            "pinhole_model_ratio": spans(uv)["roof_over_coping_dx"],
            "forward_distorted_model_ratio": spans(projected)["roof_over_coping_dx"],
            "fitted_rms": errors(projected[start:], frame(UV)[start:])["radial_rms_px"]}


def report():
    f = 16*hypot(3280, 2464)/hypot(36, 24)
    lines = (LINES - [1232, 1640, 1232, 1640])*(960/3280)+[360, 480, 360, 480]
    data = {
        "photo": {"name": "p04-detail.jpg", "size": [3280, 2464],
                  "sha256": "c44f42c6ddf0e33a85d18706013a2d53c33bb57227359718978915d139425669",
                  "focal_mm": 1.65, "equivalent_mm": 16,
                  "approx_full_vertical_deg": degrees(2*atan(1232/f)),
                  "hotel_uv_orig": UV.tolist(), "housing_uv_orig": SV.tolist(), "vertical_yx_yx_orig": LINES,
                  "rough_hotel_vertical_check": reference_roll(lines)},
        "units": "metres, degrees, centred 960 by 720 unless labelled orig or 1600x1200",
        "photo_hotel": spans(frame(UV)),
        "controls_xyz_uv_weight_scale": dict(zip(NAMES, np.c_[HOTEL[:, :3], frame(UV), TOL])),
        "housing_check_xyz_uv": dict(zip(HOLD_NAMES, np.c_[HOUSING[:, :3], frame(SV)])),
        "trials": {}, "stress": {},
    }
    for name, start in (("wide", 0), ("podium", 3)):
        data["trials"][name] = trial(name, start)
        data["stress"][name] = {
            "radial": [stress(start, k=k) for k in [-.06, -.03, 0., .03, .06]],
            "priors": [stress(start, roll_sd=r, focal_sd=f) for r in [.25, 1.5] for f in [1.5, 5.]],
        }
    return rounded(data)


if __name__ == "__main__":
    print(json.dumps(report(), ensure_ascii=False, indent=2, allow_nan=False))
