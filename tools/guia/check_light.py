"""Exercise the offline projection with metre-scale geometry, independent of Godot."""
import os
from pathlib import Path
from struct import pack
from subprocess import run
from sys import argv
from tempfile import TemporaryDirectory

SIDE = 40


def world(harbour=False, boxes=0, frontage=None):
    tag = b"HL02" if harbour else b"GL03"
    data = bytearray(pack("<4sIIfff", tag, SIDE, SIDE, 0.0, 0.0, 1.0))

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
    # In GL03 the third roof belongs to the district. The HK export
    # has three mesh groups and retains its zero box count.
    put("I", 1 + int(frontage is not None))
    slab(10, 10, 5, 15)
    if frontage is not None:
        material, level, *overrides = frontage
        pigment = overrides[0] if overrides else (.8, .7, .5)
        put("4I", 1, 4, 6, 4)
        for dz in (11., 14.):
            for dy in (level, level+2.):
                put("3f", 6., dy, dz)
        put("6I", 0, 1, 2, 2, 1, 3)
        for _ in range(4):
            put("4f", *pigment, material/255.)
    put("I", 1 if harbour else 2)
    slab(30, 10, 5, 15)
    if harbour:
        put("I", 1)
    slab(24, 23, 6, 7)
    if harbour:
        put("I", boxes)
    # A pruned crown four times wider down the street than across it.
    put("I10f", 1, 22.5, 3, 15.5, 9, 0, 0, 10, 2.5, 0, 0)
    return data


def pixel(data, x, z):
    offset = (z * SIDE + x) * 4
    return data[offset:offset+4]


def pixel_half(data, x, z):
    start = (z * (SIDE // 2) + x) * 4
    return data[start+1:start+4]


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
    geometry.write_bytes(world(harbour=True))
    run([program], cwd=work, check=True)
    assert (work/"roofs.rgba").read_bytes() == rooms
    assert (work/"pavement.rgba").read_bytes() == field
    # Compare the same face as dark glass, a street-level light, and
    # a bright sign far overhead. R is reserved for runtime street lamps.
    assert (work/"harbour.rgba").read_bytes() == bytes(SIDE*SIDE)
    for material, y, rgb in [(2,4,(1,1,1)), (3,4,(.6,.6,.6)), (4,4,(.6,.6,.6)),
                             (5,4,(1,.1,.05)), (5,4,(.02,.05,1)), (12,4,(.7,.4,.1)),
                             (12,4,(.15,.28,.96)), (12,27,(1,1,1))]:
        geometry.write_bytes(world(harbour=True, frontage=(material,y,rgb)))
        run([program], cwd=work, check=True)
        raw = (work/"harbour.rgba").read_bytes()
        assert len(raw) == SIDE*SIDE and not any(raw[0::4])
        if material == 2 or y>20:
            assert not any(raw)
        else:
            red, green, blue = pixel_half(raw, 4, 6)
            assert green > 0
            if material == 3 or (material in (5, 12) and rgb[0] > rgb[2]):
                assert red > blue, "expected amber return"
            else:
                assert blue > red, "expected cool return"
            assert not any(pixel_half(raw, 8, 6)), "bounced through a tall building"
            assert not any(pixel_half(raw, 17, 6)), "unbounded window light"
    for malformed in (source[:-1], source+b"?", b"GL01"+source[4:],
                      b"GL02"+source[4:], world(harbour=True, boxes=1)):
        geometry.write_bytes(malformed)
        result = run([program], cwd=work, capture_output=True)
        assert result.returncode == 1 and result.stderr
    print("Projection, roof, terrace, shade, directional pruning and input checks passed.")


if __name__ == "__main__":
    with TemporaryDirectory(dir=os.environ["GUIA_LIGHT_DIR"]) as temp:
        check(Path(argv[1]).resolve(strict=True), Path(temp))
