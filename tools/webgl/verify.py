"""Verify the reviewed export template and the two engine files Godot actually wrote."""
import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
TEMPLATE = HERE / 'scene-4.7.2.zip'
DIGEST = 'f0bea9d4568ea6a5eae455df16e19cee4c3fc5e53dc7e89c901ac3e378dd7c00'
PATCH = '1b2694f1b1d49d8b875e89b165cfb8ac02ac2e9d246476488a39c5137bfaed5e'


def verify(template, exported=None, rebuilt=None):
    if sha256(template.read_bytes()).hexdigest() != DIGEST or sha256((HERE / 'scene.patch').read_bytes()).hexdigest() != PATCH:
        raise ValueError('Unexpected Godot WebGL release template or patch')
    with ZipFile(template) as archive:
        if rebuilt:
            with ZipFile(rebuilt) as other:
                if sorted(archive.namelist()) != sorted(other.namelist()):
                    raise ValueError('Unexpected Godot Web template contents')
                for filename in archive.namelist():
                    if archive.read(filename) != other.read(filename):
                        raise ValueError('Rebuilt template differs at ' + filename)
        if exported:
            for suffix in ('.js', '.wasm'):
                if archive.read('godot' + suffix) != Path(str(exported) + suffix).read_bytes():
                    raise ValueError('The exporter did not use the reviewed web engine for ' + suffix)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--exported', type=Path, help='path to exported filename without the suffix')
    parser.add_argument('--rebuilt', type=Path, help='independent export template zip from SCons')
    args = parser.parse_args()
    verify(TEMPLATE, args.exported, args.rebuilt)
