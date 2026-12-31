"""Event geography in *forward* metres. Reverse the driver, never the survey."""
import csv
from dataclasses import asdict, dataclass
import numpy as np


# The place names refer to the next district / interchange on C1.
# No exit arrows, branch shields or obsolete destinations from historic photos.
NAMES = {
    '芝公園': 'Shibakoen', '一ノ橋JCT': 'Ichinohashi', '霞が関': 'Kasumigaseki',
    '三宅坂JCT': 'Miyakezaka', '代官町': 'Daikancho', '竹橋JCT': 'Takebashi',
    '神田橋': 'Kandabashi', '江戸橋JCT': 'Edobashi', '宝町': 'Takaracho',
    '銀座': 'Ginza', '汐留': 'Shiodome', '浜崎橋JCT': 'Hamazakibashi',
    '谷町JCT': 'Tanimachi',
}

# Prefer long approaches to signing over an obstructed sign at the actual exit.
# Station targets are derived from access.csv, then adjusted for physical space.
ADVANCE = {
    1: (
        ('芝公園', 600), ('一ノ橋JCT', 500), ('霞が関', 600), ('三宅坂JCT', 200),
        ('代官町', 200), ('竹橋JCT', 300), ('神田橋', 300), ('江戸橋JCT', 500),
        ('宝町', 300), ('銀座', 350), ('汐留', 300), ('浜崎橋JCT', 800),
    ),
    -1: (
        ('浜崎橋JCT', 200), ('汐留', 300), ('銀座', 400), ('宝町', 600),
        ('江戸橋JCT', 300), ('神田橋', 700), ('竹橋JCT', 300), ('代官町', 400),
        ('三宅坂JCT', 1200), ('霞が関', 750), ('谷町JCT', 400), ('芝公園', 650),
    ),
}

# Route confirmation plates between the large assemblies. Keep the left-hand
# windows on the viaduct free at the Tower and the round Palaceside stairs.
SHIELDS = ((522, -1), (1072, -1), (1850, -1), (2166, 1), (2880, -1),
           (3668, 1), (6376, -1), (7276, -1), (8170, 1), (8946, -1),
           (9810, 1), (12520, -1), (13230, -1), (13734, -1))


@dataclass(frozen=True)
class Gate:
    station: float
    destination: str
    direction: int
    name: str
    english: str
    metres: int
    distance: float
    bend: bool
    advisory: bool

    def record(self):
        return asdict(self)


def timetable(q):
    return np.array([d for part in range(3)
                     for d in (22+part*q.length/3, q.length-22-part*q.length/3)])


def separations(q, stations):
    """Along-course separation from the nearest timed frame, light and roof."""
    s = np.asarray(stations, float)
    times = np.min(abs(s[..., None] - timetable(q)), axis=-1)
    lights = np.min(abs(s[..., None] - np.array([q.s[i] for i, _ in q.lamps])), axis=-1)
    roofs = np.min([np.maximum(0., np.maximum(lo-s, s-hi)) for lo, hi, _ in q.covers], axis=0)
    return times, lights, roofs


def gates(q, source, direction):
    with (source/'alignment'/'access.csv').open(encoding='utf-8-sig') as f:
        places = {e['name']: float(e['near_s_m']) for e in csv.DictReader(f)
                  if e['outer_access'] in ('both', 'entry', 'exit', 'junction')}
    boards = []
    for name, distance in ADVANCE[direction]:
        target = places[name]
        nominal = target-direction*distance
        near = np.flatnonzero(abs(q.s-nominal) <= 18.)
        stations = q.s[near]
        times, lights, roofs = separations(q, stations)
        valid = (times > 34.) & (lights > 7.) & (roofs > 28.)
        assert valid.any(), (name, direction, nominal)
        # Slight preference for a straight approach, within the distance budget.
        bend = abs(q.k[near-direction*14])
        penalty = abs(stations-nominal)+bend*150
        j = near[np.argmin(np.where(valid, penalty, np.inf))]
        d = (target-q.s[j])*direction
        assert d > 0 and abs(d-distance) < 20.
        boards.append(Gate(
            round(q.s[j], 3), name, direction, name.removesuffix('JCT'), NAMES[name],
            distance, round(d, 2),
            direction == 1 and name in ('江戸橋JCT', '浜崎橋JCT'),
            (direction, name) in ((1, '汐留'), (1, '江戸橋JCT'), (-1, '汐留'),
                                 (-1, '江戸橋JCT'), (-1, '浜崎橋JCT'))))
    assert np.min(np.diff([g.station for g in boards])*direction) > 300
    return boards


def shields(q, boards):
    for s, side in SHIELDS:
        if min(abs(s-g.station) for g in boards) < 46:
            continue
        near = np.flatnonzero((abs(q.s-s) < 21) & (q.kind == 'deck'))
        if not len(near):
            continue
        times, lights, _ = separations(q, q.s[near])
        good = near[(times > 34.) & (lights > 6.)]
        if len(good):
            i = good[np.argmin(abs(q.s[good]-s))]
            yield i, side


def nihonbashi(q):
    """Snap the two bridge markers to one cross-section clear of the lamp."""
    def deck_station(target, span):
        near = np.flatnonzero((abs(q.s-target) <= span) & (q.kind == 'deck'))
        times, lights, roofs = separations(q, q.s[near])
        good = near[(times > 34.) & (lights > 7.) & (roofs > 28.)]
        assert len(good), target
        return good[np.argmin(abs(q.s[good]-target))]
    # The ground datum projects to 9,024 m along the outer carriageway.
    # Keep the crossbeam beyond the landmark and before the split timer.
    bridge = deck_station(9024, 12.)
    frame = deck_station(9072, 5.)
    assert 46. <= q.s[frame]-q.s[bridge] <= 75.
    return bridge, frame


def bends(q):
    """Cover R100 and tighter, merging split curvature peaks on the same arc."""
    severe = np.flatnonzero(abs(q.k) >= .01)
    groups = np.split(severe, np.flatnonzero(
        (np.diff(severe) > 8) | (q.k[severe[:-1]]*q.k[severe[1:]] < 0))+1)
    # The approach to Shibakoen has distinctive panels on the long left arc,
    # even though most of that arc is more open than the numerical threshold.
    for a, b in ((394, 418), (914, 974)):
        groups.append(np.flatnonzero((q.s >= a) & (q.s <= b)))
    for group in sorted(groups, key=lambda g: g[0]):
        side = int(np.sign(q.k[group[0]]))
        a, b = group[0], group[-1]
        while a > 0 and q.k[a-1]*side > .002 and group[0]-a < 12:
            a -= 1
        while b+1 < len(q.k) and q.k[b+1]*side > .002 and b-group[-1] < 12:
            b += 1
        # Never place an arrow on the opposite part of a closely spaced S.
        ok = (abs(timetable(q)[:, None]-q.s[a:b+1]).min(axis=0) > 31.)
        ids = np.arange(a, b+1)[ok]
        if len(ids) % 2 == 0:
            ids = np.r_[ids, ids[-1]+1]
        assert len(ids) >= 3 and np.all(q.k[ids]*side > 0)
        assert np.all(np.diff(ids) == 1)
        yield ids[0], ids[-1], side
