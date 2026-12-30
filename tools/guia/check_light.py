"""Exercise the offline projection with metre-scale geometry, independent of Godot."""
import os
from pathlib import Path
from struct import pack
from subprocess import run
from sys import argv
from tempfile import TemporaryDirectory

SIDE = 40


def world():
    data = bytearray(pack("<4sIIfff", b"GL02", SIDE, SIDE, 0.0, 0.0, 1.0))

    def put(fmt, *values):
        data.extend(pack("<" + fmt, *values))

    def slab(x, z, w, y):
        put("4I", 1, 4, 6, 0)
        for dx in (0, w):
            for dz in (0, w):
                put("fff", x + dx, y, z + dz)
        put("6I", 0, 1, 2, 2, 1, 3)

    # Two opposite directions followed by a low sun from positive Z.
    put("9f", 1, 1, 0, -1, 1, 0, 0, .25, 1)
    slab(0, 0, SIDE, 3)
    for x in [10, 30]:
        put("I", 1)
        slab(x, 10, 5, 15)
    put("I", 4)
    for dx in (0, 6):
        for dz in (0, 6):
            put("3f", 24+dx, 7, 23+dz)
    # A pruned crown four times wider down the street than across it.
    put("I10f", 1, 22.5, 3, 15.5, 9, 0, 0, 10, 2.5, 0, 0)
    return data


def pixel(data, x, z):
    offset = (z * SIDE + x) * 4
    return data[offset:offset+4]


def check(program, work):
    geometry = work/"geometry.bin"
    source = world()
    geometry.write_bytes(source)
    run([program], cwd=work, check=True)
    rooms = (work/"roofs.rgba").read_bytes()
    field = (work/"pavement.rgba").read_bytes()
    assert len(rooms) == len(field) == SIDE * SIDE * 4
    assert pixel(rooms, 12, 12)[0] == 19 and pixel(rooms, 26, 25)[0] == 9
    assert pixel(rooms, 4, 7)[2] == 6
    assert pixel(rooms, 22, 17)[3] > 0 and pixel(rooms, 24, 15)[3] == 0
    assert pixel(field, 7, 12)[1] == 12 and pixel(field, 7, 12)[2] == 2
    assert pixel(field, 17, 12)[2] == 12 and pixel(field, 12, 2)[3] == 13
    assert pixel(field, 7, 12)[0] > pixel(field, 1, 37)[0]
    for malformed in (source[:-1], source+b"?", b"GL01"+source[4:]):
        geometry.write_bytes(malformed)
        result = run([program], cwd=work, capture_output=True)
        assert result.returncode == 1 and result.stderr
    print("Projection, roof, terrace, shade, directional pruning and input checks passed.")


if __name__ == "__main__":
    with TemporaryDirectory(dir=os.environ["GUIA_LIGHT_DIR"]) as temp:
        check(Path(argv[1]).resolve(strict=True), Path(temp))
