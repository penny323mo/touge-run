#!/usr/bin/env python3
"""Summarise the same browser gestures across cold and subsequent selections."""
import json
import sys
from pathlib import Path


def summarise(path):
    d = json.loads(path.read_text())
    actions = {a['id']: a for a in d['runs']}
    cold = [a for k, a in actions.items() if k.endswith('1')]
    again = [a for k, a in actions.items() if k.endswith('2')]
    # Older captures have no 'order' field and contained eight cars.
    expected = 10
    if 'order' in d:
        order = d['order']
        if len(set(order)) != 16 or len(order) != 16:
            raise ValueError(f'{path} incorrect vehicle count')
        expected = len(order) + 2
        for n in [1, 2]:
            if any(f'{key}{n}' not in actions for key in order + ['road', 'bay']):
                raise ValueError(f'{path} missing second pass or vehicle')
    if len(cold) != len(again) or len(cold) != expected or d['errors']:
        raise ValueError(f'{path} incomplete capture')
    # First rAF after the initial shader links is a proxy for setup, not
    # input-to-photon latency. The launch overlay itself can close earlier.
    limit = d['runs'][0]['t']
    end = max(e[0] for e in d['events'] if e[0] < limit and e[1] == 'linkProgram')
    paint = next(t for t in d['frames'] if t >= end)
    return [path.parent.parent.name, path.stem, d['hash'][:8], d['launch'], round(paint),
            actions['tofu1']['maxMs'], actions['gt1']['maxMs'], actions['road1']['maxMs'],
            max(a['maxMs'] for a in cold), max(a['maxMs'] for a in again),
            sum(a['link'] for a in again)]


print('| Build | Route | SHA | Launch | After links | TOFU | GT | Road | 1st max | 2nd max | 2nd links |')
print('| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |')
for root in map(Path, sys.argv[1:]):
    for record in sorted(root.glob('*.json')):
        print('| ' + ' | '.join(map(str, summarise(record))) + ' |')
