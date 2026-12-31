"""Positions shared by terrain, trees and architectural details. Positive offset is right."""
from dataclasses import dataclass
import json

import numpy as np
import shapely as sh

from geo import local, rows, smooth
from earthworks import Earthworks


@dataclass(frozen=True)
class Stop:
    s: float
    side: int
    name: str
    shelter: bool
    bay: bool

    @property
    def depth(self):
        return 5.35 if self.bay else 3.15 if self.shelter else 2.05

    @property
    def length(self):
        return 33. if self.bay else 13. if self.shelter else 5.

    def apron(self, s):
        return self.depth * (1 - smooth(abs(s-self.s), self.length*.30, self.length*.5))


def stations(survey):
    """KMB station records identify neighbourhoods. Bay edges refine stop positions."""
    raw = json.loads((survey / "kmb51.json").read_text(encoding="utf-8"))
    result = []
    for s, _, name, _, _, sequence, *_ in raw:
        # Route 51 is a loop. Both halves of this snapshot say "outbound".
        # Sequence 18 is the turn at Sheung Tsuen outside the surveyed strip.
        side = -1 if int(sequence)<18 else 1
        # Bus coordinates can be on the far side of the survey line.
        # Place the shelter by the lay-by, not at the centre of the traffic lane.
        s = {6331.7:6353., 6416.7:6420., 7411.8:7404., 4477.5:4472.,
             4467.8:4480., 5023.9:5016., 9500.8:9506.}.get(s, s)
        bay = s in (6353., 6420., 7404., 4472., 5016., 9506.)
        shelter = s in (1051.8, 1903.8, 2991.2, 4472., 5016., 6353., 6420.,
                        9506., 9899.9, 10816.8, 11192.4)
        result.append(Stop(s, side, name, shelter, bay))
    if not {(6353.,1),(6420.,-1),(7404.,-1),(4472.,-1),(4480.,1)} <= {(v.s,v.side) for v in result}:
        raise ValueError("Unexpected Route 51 loop or bay alignment")
    return result


def interval_field(s, start, end, feather):
    return smooth(s, start-feather, start) * (1-smooth(s, end, end+feather))


# Digitised centre of each branch between the RM lines on iB1000 sheet 6-SE-5A.
# Tai Mo Shan's fork has a separate triangular grass island.
ISLAND = local([[828902.7,829595.7], [828896.2,829586.7],
                [828896.2,829585.0], [828906.6,829584.7]])
SPURS = (
    (np.array([[828889.,829579.7], [828894.,829582.3], [828901.3,829582.],
               [828909.5,829581.5], [828917.,829576.4], [828943.,829559.],
               [828965.,829544.5]]), 3.1),
    (np.array([[828905.2,829600.4], [828906.3,829594.9], [828910.2,829586.1],
               [828917.,829576.4]]), 2.7),
    (np.array([[828897.,829696.8], [828891.1,829701.1], [828887.,829705.7],
               [828881.,829719.9], [828876.9,829729.1], [828865.,829736.5]]), 2.9)
)

# Planimetric extents only. Game road height through the deck comes from the road compiler.
BRIDGES = ((1640,1656), (2932,2960), (4040,4058), (7498,7510), (8370,8424))


class Sites:
    def __init__(self, study, road):
        survey = study / "survey"
        self.stops = stations(survey)
        self.pavilions = []
        for r in rows(survey/"landmarks.csv"):
            if r["code"] == "PAV":
                self.pavilions.append((float(r["centre_s_m"]), local([float(r["e"]), float(r["n"])]),
                                       float(r["edge1_m"]), float(r["edge2_m"])))
        self.spurs = [(sh.LineString(local(en)), half) for en,half in SPURS]
        self.island = sh.Polygon(ISLAND)
        self.branches = sh.union_all([p.buffer(w) for p,w in self.spurs]).difference(self.island)
        self.clear = [self.branches.buffer(2.2), self.island.buffer(1.5)]
        self.works = Earthworks(road,study,BRIDGES)
        self.clear.append(self.works.chutes)
        self.retaining = [self.verge(road,cut.start,cut.end,cut.side,2.16) for cut in self.works.cuts]
        self.clear.extend(self.retaining)
        self.clear.extend(sh.LineString([a,b]).buffer(1.54) for a,b in self.works.flights.values())
        for _,centre,w,d in self.pavilions:
            self.clear.append(sh.Point(centre).buffer(max(w,d)*.78+1.5))
        for a,b,side,width in ((6190,6228,1,21), (6291,6301,1,3.8), (6306,6340,-1,13),
                               (7393,7428,-1,18), (8414,8427,-1,12), (4468,4489,1,4),
                               (4260,4268,1,3.7), (4497,4513,1,3.9), (9515,9543,-1,10), (9515,9543,1,11)):
            self.clear.append(self.verge(road, a, b, side, width))
        for row in rows(survey/"sight.csv"):
            if float(row["terrain_clearance_m"])>0 and float(row["eye_m"])==.9:
                a,b = float(row["start_s"]),float(row["end_s"])
                path = sh.LineString(road.frame([a,b]).at(-float(row["left_m"])))
                self.clear.append(path.buffer(.57))
        for stop in self.stops:
            reach = stop.length*.5+1
            self.clear.append(self.verge(road, stop.s-reach, stop.s+reach, stop.side, stop.depth+1))
        for a,b in BRIDGES:
            for side in (-1,1):
                self.clear.append(self.verge(road, a-1, b+1, side, 6))
        end = road.frame(road.length)
        # The flared approach and village ring remain outside the playable road.
        # Move the traffic island 6 m beyond its mapped centre for the run-off.
        self.exit = end.xz + end.forward*15.2 + end.right*2.2
        self.clear.append(sh.Point(self.exit).buffer(19))
        self.entry_street = sh.LineString([[-119.,23.5],[-86.,12.],[-44.,7.],
                                          [-16.,4.],[10.,.2],[44.,-.5],[82.,-3.9],[126.,-12.]])
        ring = np.array([[-107.,77.],[-74.,54.],[-44.,38.],[-23.,26.],[-12.,19.],
                         [2.,15.],[17.,15.],[36.,11.],[52.,6.],[86.,-12.]])
        self.exit_street = sh.LineString(end.at(ring[:,0])+end.forward*ring[:,1,None])
        self.start_span = sh.LineString([road.xy[0],road.xy[0]-road.frame(0).forward*8.])
        self.finish_span = sh.LineString([end.xz,self.exit])
        self.feeder = sh.union_all([self.entry_street.buffer(7.7),self.exit_street.buffer(5.1),
                                   self.start_span.buffer(6.),self.finish_span.buffer(6.6),
                                   sh.Point(self.exit).buffer(13.2)])
        self.clear.append(self.feeder.buffer(.57))

    @staticmethod
    def verge(road, a, b, side, width):
        f = road.frame(np.linspace(a,b, max(3,int((b-a)/2)+1)))
        q = np.concatenate([f.at(side*(f.w+.25)), f.at(side*(f.w+width))[::-1]])
        return sh.make_valid(sh.Polygon(q))

    def flatten(self, raw, xz, s, off, road):
        """Grade stop aprons and local structures before the continuous roadway cut."""
        road_y = np.interp(s, road.s, road.y)
        gap = abs(off) - np.interp(s, road.s, road.w)
        grade = raw.copy()
        for stop in self.stops:
            idx = np.where((abs(s-stop.s) < stop.length*.5+3) &
                           (off*stop.side > 0) & (gap < stop.depth+3.5))[0]
            inside = stop.apron(s[idx])
            alpha = (1-smooth(gap[idx]-inside, .1, 2.8)) * smooth(inside, .0,.85)
            grade[idx] += (road_y[idx]-.21-grade[idx])*alpha
        for station,centre,w,d in self.pavilions:
            dist = np.linalg.norm(xz-centre, axis=1)
            radius = max(w,d)*.65
            idx = np.where(dist < radius+2)[0]
            lip = {7414:.68, 8420:.12}.get(int(station))
            if lip is not None:
                value = road.frame(station).y + lip
            else:
                value = np.median(grade[idx])
            grade[idx] += (value - grade[idx]) * (1-smooth(dist[idx],radius,radius+2.))
        for a,b,side,width in ((6327,6337,-1,2.7),(4472,4484,1,2.7),(9518,9544,-1,3),
                               (9518,9544,1,3),(6294,6299,1,2.5)):
            idx = np.where((s>a-3)&(s<b+3)&(off*side>0)&(gap<width+2))[0]
            factor = interval_field(s[idx],a,b,3) * (1-smooth(gap[idx],width,width+2))
            grade[idx] += (road_y[idx]-.19-grade[idx]) * factor
        dist = np.linalg.norm(xz-self.exit, axis=1)
        grade += (road.y[-1]-.36-grade) * (1-smooth(dist,17,24))
        # Leave the first 1.15 m beyond the rail low at steep bends.
        # Use distance to the nearest road, not a normal extrusion.
        mix = smooth(gap,1.15,3.3)
        return (road_y-.30)*(1-mix) + grade*mix
