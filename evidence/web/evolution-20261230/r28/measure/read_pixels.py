"""Read-only grayscale samples from local files via macOS ImageIO."""
import ctypes as C
from pathlib import Path

import numpy as np


def _api(framework, name, result, *args):
    library = C.CDLL(f"/System/Library/Frameworks/{framework}.framework/{framework}")
    fn = getattr(library, name)
    fn.argtypes, fn.restype = args, result
    return fn


def image(src):
    class Rect(C.Structure):
        _fields_ = [(n, C.c_double) for n in 'xywh']

    ptr, size = C.c_void_p, C.c_size_t
    raw = str(Path(src).resolve()).encode('utf8')
    url = _api('CoreFoundation', 'CFURLCreateFromFileSystemRepresentation',
               ptr, ptr, C.c_char_p, size, C.c_bool)(None, raw, len(raw), False)
    stream = _api('ImageIO', 'CGImageSourceCreateWithURL', ptr, ptr, ptr)(url, None)
    im = _api('ImageIO', 'CGImageSourceCreateImageAtIndex', ptr, ptr, size, ptr)(stream, 0, None)
    if not im:
        raise ValueError(f"Image unreadable: {src}")
    cg = 'CoreGraphics'
    w, h = [_api(cg, 'CGImageGet'+k, size, ptr)(im) for k in ('Width', 'Height')]
    space = _api(cg, 'CGColorSpaceCreateDeviceGray', ptr)()
    pixels = np.empty((h, w), np.uint8)
    ctx = _api(cg, 'CGBitmapContextCreate', ptr, ptr, size, size, size, size,
               ptr, C.c_int)(pixels.ctypes.data, w, h, 8, w, space, 0)
    _api(cg, 'CGContextDrawImage', None, ptr, Rect, ptr)(ctx, Rect(0, 0, w, h), im)
    for fn, value in [('CGContextRelease', ctx), ('CGColorSpaceRelease', space),
                      ('CGImageRelease', im)]:
        _api(cg, fn, None, ptr)(value)
    for obj in [stream, url]:
        _api('CoreFoundation', 'CFRelease', None, ptr)(obj)
    return pixels
