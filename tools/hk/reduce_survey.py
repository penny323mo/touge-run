"""Distil the CSDI Portal surveys into the small tables needed for the road bake."""
import argparse
import csv
from pathlib import Path


def read(folder, name):
    with (folder / (name + '.csv')).open(encoding='utf-8-sig') as stream:
        return list(csv.DictReader(stream))


def reduce(harbour, twisk, out):
    out.mkdir(exist_ok=True, parents=True)

    def project(name, rows, fields):
        with (out / (name + '.csv')).open('w', newline='', encoding='utf-8') as stream:
            writer = csv.writer(stream, lineterminator='\n')
            writer.writerow(fields.split())
            writer.writerows([row[key] for key in fields.split()] for row in rows)

    guide = read(harbour, 'guide')
    assert len(guide) == 1367
    project('harbour', guide, 's_m e n mid_e mid_n span_m z_smooth_mPD')
    tunnel = read(harbour, 'tunnel')
    project('underpass', tunnel[::4] + tunnel[-1:],
            's_m road_z_mPD roof_z_mPD left_m right_m westbound_near_right_m westbound_far_right_m')
    project('crossings', read(harbour, 'footbridges'),
            's_m objectid model cross_start_m cross_end_m model_low_m model_top_m')
    road = []
    for survey, ground, pavement in zip(read(twisk, 'sections'), read(twisk, 'terrain'),
                                         read(twisk, 'pavement_crosscheck'), strict=True):
        assert float(survey['s_m']) == float(ground['s_m']) == float(pavement['s_m'])
        road.append(ground | pavement | survey)
    assert len(road) == 5720
    project('twisk', road, 's_m e n rm_left_m rm_right_m z_ground_mPD hyd_left_m hyd_right_m')
    project('decks', read(twisk, 'bridges'), 's_m model_top_mPD')
    project('slow', read(twisk, 'slow_markings'), 's_m left_m suggested_heading_deg')
    for key,source in (('harbour',harbour),('twisk',twisk)):
        lights = [p for p in read(source,'nearby') if p['type']=='LPO' and abs(float(p['left_m']))<=13.]
        project(key+'_lamps',lights,'s_m e n')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ('harbour', 'twisk', 'out'):
        cli.add_argument(name, type=Path)
    args = cli.parse_args()
    reduce(args.harbour, args.twisk, args.out)
