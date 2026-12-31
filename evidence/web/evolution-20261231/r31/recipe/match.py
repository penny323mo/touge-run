"""Check image identity and camera parity in the selected native captures."""
from pathlib import Path
import hashlib
import json

root = Path(__file__).resolve().parents[1]
pairs = 0
frames = 0
for camera in sorted((root / 'after').glob('*.json')):
    current = json.loads(camera.read_bytes())
    assert current['size'] == '(1584, 732)' and current['scale'] == 1.
    assert current['msaa'] == 2  # Godot Viewport.MSAA_4X
    for phase in ['after','before','layout']:
        f = root / phase / camera.name
        if phase != 'after' and not f.exists():
            continue
        shot = json.loads(f.read_bytes())
        image = f.with_suffix('.png').read_bytes()
        assert image[:8] == b'\x89PNG\r\n\x1a\n'
        assert shot.pop('hash') == hashlib.sha256(image).hexdigest(), f
        assert shot == {k:v for k,v in current.items() if k != 'hash'}, f
        if phase != 'after':
            assert image != camera.with_suffix('.png').read_bytes(), f
            pairs += 1
        frames += 1
assert pairs >= 7 and frames >= 18, (pairs,frames)
print(f'{frames} race frames checked, {pairs} matched comparisons')
