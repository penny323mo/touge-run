"""Compare the predeclared ground and chase views. Inputs are all measured
in 8-bit screenshot values. This is a display-code check, not photometry.
Run after surfaces.py and portico_probe.py, passing the capture label.
"""
import csv
import json
from pathlib import Path
from statistics import mean
import sys

out = Path(__file__).resolve().parents[1] / 'test'
label = sys.argv[1]
hotel = json.loads((out / (label+'-hotel.json')).read_text())
rail = json.loads((out / (label+'-rail.json')).read_text())

for key in ['east_walk','front']:
    assert hotel['night-ground']['areas'][key]['delta'] >= 8, key
for key in ['asphalt','sky','lantern']:
    assert hotel['night-ground']['areas'][key]['mean_absolute_change'] < 1, key
for key in ['sky','asphalt']:
    assert hotel['day-ground']['areas'][key]['mean_absolute_change'] < 1, key

sunny = {'bridge-high','reverse-high'}
views = {k+'-'+q for k in ('bridge','reverse','overcast','night','reverseRain') for q in ('high','low')}
assert set(rail)==views
for name, row in rail.items():
    regions = row['areas']
    print(name, 'shaded rail', regions['shade']['delta'], 'road', regions['road']['delta'])
    if name in sunny:
        assert regions['shade']['delta'] < -8, name
        assert abs(regions['road']['delta']) < 3, name
        if 'light' in regions:
            assert abs(regions['light']['delta']) < 3, name
    else:
        assert abs(regions['shade']['delta']) < 3, name

def portico(file):
    with file.open() as stream:
        data = list(csv.DictReader(stream))
    def pavement(col,x,z):
        return float(next(r[col+'_median_Yprime'] for r in data if (float(r['x']),float(r['z']))==(x,z)))
    def group(pts):
        return mean(pavement('night',x,-319.37) for x in pts)
    difference = group([-24.44,-23.0])-group([-27.27,-20.17])
    base = [pavement(t,-17.18,-314.83)-pavement(t,-17.86,-314.83) for t in ['day','night']]
    print(file.name, 'pool contrast',round(difference,2),'plinth day/night',*[round(x,2) for x in base])
    return difference,base

before,_ = portico(out/'portico-before.csv')
after,base = portico(out/(label+'-light.csv'))
assert before < 3.0 and after >= 10 and min(base) >= 12
print('PASS',label)
