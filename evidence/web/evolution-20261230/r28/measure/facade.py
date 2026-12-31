"""Reproduce relative facade measurements from the unmodified reference photos.

macOS and NumPy. Run python3 -B facade.py PHOTO_DIR GAME_STILLS_DIR > facade.json.
Data are raw image coordinates (left, top origin). No image files are written.
"""
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

from read_pixels import image


# Order: first row west/east, last visible row west/east near podium occlusion.
# Cap endpoints are the top of the projecting roof, not its lower shadow.
# The east cap is cropped out in 05. No point is supplied for that endpoint.
PICKS = {
    'p02-detail.jpg': ([[1614,918],[2505,634],[1511,1973],[2522,1912]],
                       [[1606,674],[2494,327]], 6),
    'p04-detail.jpg': ([[804,481],[1371,393],[749,1147],[1360,1123]],
                       [[794,308],[1378,203]], 5),
    'p01.jpg': ([[478,238],[615,180],[469,404],[625,389]],
                [[473,201],[614,130]], 2),
    'p03.jpg': ([[152,175],[363,78],[154,441],[403,401]],
                [[142,113],[355,1]], 2),
    'p05.jpg': ([[576,166],[790,56],[579,411],[827,384]],
                [[565,111],None], 2),
    'day-plaza.png': ([[638,327],[942,211],[581,771],[944,729]],
                      [[632,259],[941,127]], 2),
    'day-wide.png': ([[399,202],[652,161],[351,555],[628,540]],
                     [[392,141],[655,94]], 2),
}

# x, first raised trim, start of blank panel, bottom at dark lobby.
# Values include the intermediate dark lines in the same vertical cut.
PODIUM = {
    'p02-detail.jpg': [2344,1918,1993,2355,[1935,1962,1991]],
    'p04-detail.jpg': [1195,1128,1168,1354,[1138,1152,1166]],
    'p03.jpg': [360,405,424,515,[409,416,423]],
    'p05.jpg': [767,384,404,487,[390,396,403]],
    'day-plaza.png': [866,738,766,931,[751,763]],
    'day-wide.png': [574,543,562,669,[551,559]],
}

# Hand picks of the repeated dark window heads within one eastern front bay.
# Only visible rows count. An additional seam at the game podium is ambiguous.
ROWS = {
    'p02-detail.jpg': [2450,[660,738,806,878,951,1024,1099,1175,
                            1253,1332,1413,1495,1579,1665,1753,1843]],
    'p04-detail.jpg': [1329,[409,455,497,539,582,625,668,711,
                            756,802,847,893,941,987,1036,1085]],
    'day-plaza.png': [922,[221,248,276,303,331,361,390,422,
                          452,483,516,550,584,619,655,691]],
}

# Major gold crossbars on the same vertical lines as the window-head picks.
CROSSBARS = {'p02-detail.jpg': [785,1002,1230,1472,1729],
             'p04-detail.jpg': [484,612,744,880,1023],
             'day-plaza.png': [241,296,383,476,577,685]}

# Apparent dark return below the podium, ending where glazing brightens.
# Each cut gives the x span, podium top, lobby top, strip end and three
# thresholds. This is a lighting-dependent visual proxy, not lintel depth.
LOBBY = {
    'p02-detail.jpg': [1850,2010,1951,2353,2460,[21,23,25]],
    'p04-detail.jpg': [991,1080,1131,1358,1412,[25,28,31]],
    'day-plaza.png': [846,886,738,931,983,[65,75,80]],
    'day-wide.png': [547,580,543,669,713,[65,75,80]],
}

# Side-wall measurements. Window and crown details are partially occluded.
SIDE = {
    'p04-detail.jpg': {
        'near_strip_x': [1409,1424],
        'narrow_strip_x': [1448,1465],
        'narrow_opening_y_approx': [497,539,577,615,656,695,737,775,820,
                                     862,904,945,990,1035,1078,1121,1166],
        'crown_diagonal_xy': [[1380,258],[1482,470]],
        'clear_recess_centres_x': [1395,1411,1426,1440],
    },
    'day-plaza.png': {'near_strip_x': [966,978], 'narrow_strip_x': [993,1024],
                      'narrow_opening_y_approx': [282,306,332,359,387,415,444,474,
                                                  504,534,566,598,631,665,699,734]},
}


def samples(a, quad, u, v):
    # Sample the source pixels, without rasterizing a rectified image.
    tl, tr, bl, br = np.array(quad, float)
    pos = (tl + (tr-tl)*u[...,None] + (bl-tl)*v[...,None]
           + (tl+br-tr-bl)*(u*v)[...,None])
    p = np.rint(pos).astype(int)
    return a[p[...,1], p[...,0]]


def intervals(signal, threshold, minimum, offset):
    edges = np.diff(np.r_[False,signal>threshold,False].astype(int))
    return [[int(i+offset),int(j+offset-1)]
            for i,j in zip(np.where(edges==1)[0],np.where(edges==-1)[0])
            if j-i>=minimum]


def frame_scan(a, q, game, large):
    # x and y axes each span 0-1000. Exclude facade boundaries from counts.
    x = np.arange(-20,1021)/1000
    y = np.arange(-15,1021)/1000
    h = np.median(samples(a,q,x[None,:],np.linspace(.09,.85,201)[:,None]),0)
    v = np.median(samples(a,q,np.linspace(.03,.97,201)[:,None],y[None,:]),0)
    th, tv = (180,180) if game else ((148,150) if large else (141,138))
    def scan(delta):
        ribs = [pair for pair in intervals(h,th+delta,4,-20)
                if 30<np.mean(pair)<950]
        bars = [pair for pair in intervals(v,tv+delta,3,-15)
                if 25<np.mean(pair)<970]
        return ribs, bars
    ribs, bars = scan(0)
    widths = np.diff(np.array(ribs),axis=1).ravel()+1
    pitches = np.diff(np.mean(ribs,axis=1))
    return {
        'thresholds': [th,tv],
        'inner_ribs_per_mille': ribs,
        'major_bands_per_mille': bars,
        'window_columns': len(ribs)+1,
        'main_bands': len(bars),
        'median_rib_width_over_pitch': round(float(np.median(widths)/np.median(pitches)),4),
        'median_band_height_over_visible_window_field':
            round(float(np.median(np.diff(np.array(bars),axis=1)+1)/1000),4),
        'threshold_minus_plus_8_columns_bands':
            [[len(r)+1,len(b)] for r,b in (scan(-8),scan(8))],
    }


def letters(a, quad, game):
    def span(mask, coords):
        run = np.convolve(mask.astype(int),np.ones(6),'same')>=4
        ix = np.where(mask & run)[0]
        return [int(coords[ix[0]]),int(coords[ix[-1]])]
    u = np.arange(45,956,2)
    v = np.arange(482 if game else 535,940,2)
    k = samples(a,quad,u[None,:]/1000,v[:,None]/1000)
    limits = [125,150,175] if game else [98,112,123]
    out = {}
    for t in limits:
        dark = k<t
        x = span(dark.mean(0)>.06,u)
        y = span(dark.mean(1)>.058,v)
        out[str(t)] = {'u':x, 'v':y, 'width':x[1]-x[0], 'height':y[1]-y[0]}
    return out


def measure(file):
    name = file.name
    q, cap, err = PICKS[name]
    a = image(file)
    game = name.endswith('.png')
    large = 'detail' in name
    body = {
        'sha256': hashlib.sha256(file.read_bytes()).hexdigest(),
        'width': a.shape[1], 'height': a.shape[0],
        'window_quad': q, 'roof_top': cap,
        'landmark_sensitivity_px': err,
        'scan': frame_scan(a,q,game,large),
    }
    ratios = []
    for i,edge in enumerate(cap):
        if edge is None:
            ratios.append(None)
            continue
        start, first, last = edge[1], q[i][1], q[i+2][1]
        fraction = (first-start)/(last-start)
        # Worst endpoint shift of the dimensionless height fraction.
        ratios.append([round(v,4) for v in
                      (fraction, fraction-2*err/(last-start),fraction+2*err/(last-start))])
    body['crown_fraction_and_sensitivity_w_e'] = ratios
    if game or large:
        body['letter_extents_per_mille_of_crown_by_threshold'] = letters(a,cap+q[:2],game)
    if name in PODIUM:
        x,start,panel,end,creases = PODIUM[name]
        body['podium'] = {'x':x,'top':start,'panel_start':panel,'lobby_top':end,
                          'crease_y':creases, 'cap_fraction':round((panel-start)/(end-start),4)}
    if name in ROWS:
        x,heads = ROWS[name]
        body['window_row_check'] = {
            'x': x, 'head_y': heads, 'crossbar_centres_y': CROSSBARS[name],
            'group_sizes': np.histogram(heads, bins=[0,*CROSSBARS[name],a.shape[0]])[0].tolist(),
            'min_5_by_5_median_strip': [int(np.median(a[y-2:y+3,x-2:x+3],axis=1).min()) for y in heads],
        }
    if name in LOBBY:
        left,right,top,edge,end,levels = LOBBY[name]
        signal = np.percentile(a[edge:end,left:right],65,axis=1)
        search = int((edge-top)*.075)
        first = [intervals(signal[search:],t,3,edge+search)[0][0] for t in levels]
        body['lobby_visual_proxy'] = {'x_half_open':[left,right],'podium_top':top,
            'soffit':edge, 'scan_stop':end, 'thresholds':levels, 'first_bright_y':first,
            'dark_strip_fraction_of_podium': [round((y-edge)/(edge-top),4) for y in first]}
    if name in SIDE:
        body['east_side'] = dict(SIDE[name])
        if 'crown_diagonal_xy' in SIDE[name]:
            (x0,y0),(x1,y1) = SIDE[name]['crown_diagonal_xy']
            readings = []
            for x in [1386,1395,1402,1411,1418,1426,1433,1440,1446]:
                y = round(y0+(x-x0)*(y1-y0)/(x1-x0))
                readings.append([x,y,int(np.median(a[y-3:y+4,x-1:x+2]))])
            body['east_side']['crown_xy_median_gray'] = readings
    return body


if __name__ == '__main__':
    ref, game_dir = map(Path,sys.argv[1:3])
    data = {name: measure((game_dir if name.endswith('.png') else ref)/name) for name in PICKS}
    print(json.dumps(data,indent=2,allow_nan=False))
