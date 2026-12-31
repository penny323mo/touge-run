"""Small range reader for the official 2025 PLATEAU Tokyo CityGML releases.

Each archive is approximately 2 GB. Only fetch the directory and selected
members. Require exact offsets and CRCs. Never fall back to a full download.
"""
from pathlib import Path
import io
import re
import struct
import zipfile
import zlib

import requests

# Source https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets (citygml).
BASE = "https://assets.cms.plateau.reearth.io/assets/"
URL = {
    "13101": BASE+"5d/dc07c5-ace7-465a-9c99-53f6d78f6164/13101_chiyoda-ku_pref_2025_citygml_1_op.zip",
    "13102": BASE+"93/1f058b-e06b-445c-ae62-2e02cdf72849/13102_chuo-ku_pref_2025_citygml_1_op.zip",
    "13103": BASE+"ea/d75459-6d62-4a1f-8081-317603bd5f8d/13103_minato-ku_pref_2025_citygml_1_op.zip",
}
# Start and total bytes of each central directory, including Zip64 footer.
INDEX = {"13101":(2099727685,7683589), "13102":(2465988982,9033816), "13103":(2033822510,7147696)}


def read_range(code, start, size):
    headers = {'Range': f'bytes={start}-{start+size-1}', 'Accept-Encoding':'identity'}
    with requests.get(URL[code], headers=headers, stream=True, timeout=65) as r:
        r.raise_for_status()
        expected = f'bytes {start}-{start+size-1}/{sum(INDEX[code])}'
        if r.status_code != 206 or r.headers.get('Content-Range') != expected:
            raise ValueError(f"Need exact PLATEAU bytes {expected}, got {r.status_code} {r.headers.get('Content-Range')}")
        data = r.content
    if len(data) != size:
        raise ValueError(f"Expected {size}, got {len(data)} bytes")
    return data


def entries(code, cache):
    """Return a mapping from relative archive path to ZipInfo in archive coordinates."""
    start,size = INDEX[code]
    cache = Path(cache)
    cache.mkdir(parents=True, exist_ok=True)
    source = cache/(code+'.index')
    if not source.is_file():
        source.write_bytes(read_range(code,start,size))
    data = source.read_bytes()
    if len(data) != size:
        raise ValueError(f"Unexpected index size in {source}")
    # zipfile cannot follow an absolute ZIP64 locator in a detached central
    # directory. Use a local locator and offset in the in-memory view.
    locator = data.rfind(b'PK\x06\x07',-42)
    if locator >= 0:
        eocd = data.rfind(b'PK\x06\x06',0,locator)
        if eocd < 0 or struct.unpack_from('<Q',data,locator+8)[0] != start+eocd:
            raise ValueError("Unexpected ZIP64 footer")
        buf = bytearray(data)
        struct.pack_into('<Q',buf,locator+8,eocd)
        struct.pack_into('<Q',buf,eocd+48,0)
        data = bytes(buf)
        offset = 0
    else:
        offset = start
    with zipfile.ZipFile(io.BytesIO(data)) as view:
        out = {item.filename:item for item in view.infolist() if not item.is_dir()}
    for item in out.values():
        item.header_offset += offset
    if not all(0 <= item.header_offset < start for item in out.values()):
        raise ValueError(f"Out-of-bounds archive member in {source}")
    return out


def fetch(code, item):
    """Download, extract and verify a single member, returning its bytes."""
    header = 30 + len(item.filename.encode("utf-8"))
    data = read_range(code,item.header_offset,min(INDEX[code][0]-item.header_offset,
                                                  header+item.compress_size+512))
    if data[:4] != b"PK\x03\x04":
        raise ValueError(f"Bad header at {item.header_offset}")
    filename,extra = struct.unpack_from("<HH",data,26)
    if data[30:30+filename].decode('utf-8') != item.filename:
        raise ValueError('Unexpected ZIP member')
    at = 30+filename+extra
    if at+item.compress_size > len(data):
        data += read_range(code,item.header_offset+len(data),at+item.compress_size-len(data))
    body = data[at:at+item.compress_size]
    if item.compress_type == zipfile.ZIP_DEFLATED:
        body = zlib.decompress(body,-15)
    elif item.compress_type != zipfile.ZIP_STORED:
        raise ValueError('Unexpected compression')
    if len(body) != item.file_size or zlib.crc32(body)!=item.CRC:
        raise ValueError(f"Corrupt data for {item.filename}")
    return body
