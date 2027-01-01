"""Embed the first-choice screen before Godot's blocking loader and wire progress + recovery."""
from pathlib import Path
import hashlib
import json
import sys


def prepare(out, tag):
    web = Path('web')
    index = out / 'index.html'
    html = index.read_text()
    photo = (web / 'showroom.jpg').read_bytes()
    name = 'showroom_' + hashlib.sha256(photo).hexdigest()[:16] + '.jpg'
    (out / name).write_bytes(photo)
    css = (web / 'launch.css').read_text().replace('__SHOWROOM__', name)
    screen = (web / 'launch.html').read_text()
    # Pages can retain the previous shell for ten minutes after index.html changes.
    shell_id = hashlib.sha256((web / 'touge_shell.js').read_bytes()).hexdigest()[:16]
    js = (web / 'launch.js').read_text()
    if js.count('__TOUGE_PACK_TAG__') != 1:
        raise ValueError('Missing course release tag in launcher')
    js = js.replace('__TOUGE_PACK_TAG__', tag)
    sizes = json.loads((out / 'packs' / tag / 'packs.json').read_text())
    # Same build, no extra manifest round-trip before the first optional pack.
    js += '\nwindow.__tougeStartup.sizes = ' + json.dumps(sizes, separators=(',', ':')) + ';'
    script = f'<script src="{tag}.js"></script>'
    # Fail the export if a new Godot template changes the loader contract.
    for old, new in [
        ('src="touge_shell.js"', f'src="touge_shell.js?v={shell_id}"'),
        ('</head>', f'<style>{css}</style>\n</head>'),
        (script, f'{screen}<script>{js}</script>\n<script src="{tag}.js" onerror="window.__tougeStartup.fail()"></script>'),
        ('const engine = new Engine(GODOT_CONFIG);', 'const engine = typeof Engine !== "undefined" && new Engine(GODOT_CONFIG);'),
        ("const statusOverlay = document.getElementById('status');", "if (!engine) { window.__tougeStartup.fail(); return; }\n\tconst statusOverlay = document.getElementById('status');"),
        ('function displayFailureNotice(err) {', 'function displayFailureNotice(err) {\n\t\twindow.__tougeStartup.fail();'),
        ("'onProgress': function (current, total) {", "'onProgress': function (current, total) {\n\t\t\t\twindow.__tougeStartup.progress(current, total);"),
    ]:
        if html.count(old) != 1:
            raise ValueError(f'Unexpected Godot web template near {old!r}')
        html = html.replace(old, new)
    index.write_text(html)


if __name__ == '__main__':
    prepare(Path(sys.argv[1]), sys.argv[2])
