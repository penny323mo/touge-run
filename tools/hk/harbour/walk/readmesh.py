"""Read the checked-in TRK-16 Godot 4 meshes and TreeField, not general .res files."""
from __future__ import annotations

import ctypes
import ctypes.util
import struct
import sys
from functools import lru_cache
from pathlib import Path

MODELS = Path("game/assets/models")
BLOCK = 4096
MAX_BYTES = 16 * 1024 * 1024  # Largest survey input (district) expands to 13,088,060 B.


@lru_cache(maxsize=1)
def _decompress():
    library = ctypes.util.find_library("zstd")
    if not library and sys.platform == "darwin":
        for prefix in ("/opt/homebrew", "/usr/local"):
            candidate = Path(prefix) / "lib/libzstd.dylib"
            if candidate.is_file():
                library = str(candidate)
                break
    if not library:
        raise RuntimeError("TRK-16 survey needs libzstd (macOS: brew install zstd)")
    decode = ctypes.CDLL(library).ZSTD_decompress
    decode.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_char_p, ctypes.c_size_t]
    decode.restype = ctypes.c_size_t
    return decode


def _read(stream, count):
    data = stream.read(count)
    if len(data) != count:
        raise ValueError("Truncated TRK-16 resource")
    return data


def _decode(stream):
    magic, codec, block, total = struct.unpack("<4sIII", _read(stream, 16))
    if (magic, codec, block) != (b"RSCC", 2, BLOCK) or not 0 < total <= MAX_BYTES:
        raise ValueError("Expected a bounded, Zstandard-compressed Godot resource")
    count = total // block + 1
    sizes = struct.unpack(f"<{count}I", _read(stream, 4 * count))
    decode = _decompress()
    buffer = ctypes.create_string_buffer(block)
    data = bytearray()
    for size in sizes:
        if not 0 < size <= 2 * block:
            raise ValueError("Unexpected compressed block size")
        chunk = _read(stream, size)
        written = decode(buffer, block, chunk, len(chunk))
        if written != min(block, total - len(data)):
            raise ValueError("Invalid Zstandard block or unexpected expanded size")
        data.extend(buffer.raw[:written])
    if not data.endswith(b"RSRC") or _read(stream, 4) != b"RSCC" or stream.read(1):
        raise ValueError("Unexpected Godot resource trailer")
    return data


def _resource(name):
    with (MODELS / f"trk16_{name}.res").open("rb") as stream:
        return _decode(stream)


def _field(data, start, label, tag):
    """Read size or count immediately after a named Variant in this mesh layout."""
    pos = data.index(label, start) + len(label)
    actual, value = struct.unpack_from("<II", data, pos)
    if actual != tag or (tag == 31 and value > len(data) - pos - 8):
        raise ValueError(f"Unexpected {label!r} field in TRK-16 mesh")
    return pos + 8, value


def triangles(name):
    """Yield material (vertex colour alpha byte) and three XYZ positions per face."""
    data = _resource(name)
    view = memoryview(data)
    start = 0
    count = data.count(b"ArrayMesh\0")
    if not count:
        raise ValueError(f"No ArrayMesh found in {name}")
    for _ in range(count):
        verts, n = _field(data, start, b"vertex_data\0", 31)
        after, vertices = _field(data, verts + n, b"vertex_count\0", 3)
        attrs, length = _field(data, after, b"attribute_data\0", 31)
        indices, size = _field(data, attrs + length, b"index_data\0", 31)
        start, items = _field(data, indices + size, b"index_count\0", 3)
        index_bytes = 2 if vertices < 65536 else 4
        if not vertices or n != vertices * 20 or length != vertices * 12:
            raise ValueError(f"Unexpected vertex layout in {name}")
        if not items or items % 3 or size != items * index_bytes:
            raise ValueError(f"Unexpected index layout in {name}")
        points = list(struct.iter_unpack("<3f", view[verts:verts + 12 * vertices]))
        kinds = view[attrs + 3:attrs + length:12]
        fmt = "<3H" if index_bytes == 2 else "<3I"
        for i, j, k in struct.iter_unpack(fmt, view[indices:indices + size]):
            if not kinds[i] == kinds[j] == kinds[k]:
                raise ValueError(f"Mixed materials on one {name} face")
            yield kinds[i], points[i], points[j], points[k]
    if data.find(b"vertex_data\0", start) != -1:
        raise ValueError(f"Unexpected extra surfaces in {name}")


def tree_points():
    """Read the XYZ translation from each twelve-float TreeField transform."""
    data = _resource("woods")
    marker = struct.pack("<II", 4, 33)
    if b"TreeField\0" not in data or data.count(marker) != 1:
        raise ValueError("Unexpected TreeField layout")
    pos = data.index(marker) + len(marker)
    count, = struct.unpack_from("<I", data, pos)
    if not count or count % 12 or pos + 4 + count * 4 > len(data):
        raise ValueError("Unexpected TreeField transform count")
    for index in range(count // 12):
        yield struct.unpack_from("<3f", data, pos + 4 + index * 48 + 36)
