"""Extract the geometry of selected public LandsD landmarks for profile measurement.

Use the CSDI catalogue and bounded HTTP byte ranges for the untextured glTF
members only. Addresses are resolved in memory. The game ships no raw models.
"""

import argparse
from hashlib import sha256
import io
import json
from pathlib import Path
import struct
import subprocess
import time
from urllib.parse import urlsplit
from zipfile import ZipFile
import zlib

import numpy as np
import requests

from tools.hk.harbour.survey import decode_gltf

CATALOGUE = "landsd_rcd_1742809441342_98380"
URL = "https://portal.csdi.gov.hk/server/rest/services/common/" + CATALOGUE + "/MapServer/0/query"
# The spatial associations are our own, verified against the footprint centroid
# and vertical extent. They are not paired keys supplied by the departments.
ANCHORS = {
    1108242547: ("11-NW-24C", "B345521825901063C0"),  # ICC
    1103122766: ("11-SW-8B", "B344541627001063C0"),  # Two IFC
    1103123390: ("11-SW-8D", "B339821618801063C0"),  # The Center
    1810069947: ("11-SW-9C", "B350821573201063C0"),  # Tamar
    1103126797: ("11-SW-9D", "B359321570101063C0"),  # Central Plaza
    1103124251: ("11-SW-9D", "B358761603301063C0"),  # HKCEC
    1103127344: ("11-SW-14A", "B346831557701063C0"),  # Bank of China Tower
    1810105325: ("11-NW-25C", "B365321848401063C0"),  # PolyU Innovation Tower
    1108242475: ("11-NW-25D", "B369491830501063C0"),  # Metropolis Tower
    1108243016: ("11-NW-25D", "B369271804901063C0"),  # Harbour Plaza
    1108242869: ("11-NW-25D", "B370731814401063C0"),  # Harbourview Horizon
    1108242115: ("11-NW-25D", "B370121843701063C0"),  # Royal Peninsula
    1108243405: ("11-SW-5B", "B371181788601063C0"),  # Harbourfront Horizon
}


def read_part(url, start, size):
    uri = urlsplit(url)
    if (
        uri.scheme != "https"
        or uri.hostname != "download.map.gov.hk"
        or uri.username
        or uri.password
        or any(c in url for c in '\n\r"\\')
    ):
        raise ValueError("Unexpected catalogue address")
    if not 0 < size <= 1900000:
        raise ValueError("Unexpected member length")
    extent = f"-{size}" if start is None else f"{start}-{start + size - 1}"
    data = subprocess.run(
        [
            "curl",
            "--silent",
            "--config",
            "-",
            "--fail",
            "--max-time",
            "90",
            "--retry",
            "2",
            "--retry-max-time",
            "120",
            "--connect-timeout",
            "12",
            "--max-filesize",
            str(size + 1),
            "--range",
            extent,
            "--write-out",
            "%{response_code}",
        ],
        input=f'url = "{url}"\n'.encode(),
        capture_output=True,
    )
    if data.returncode or data.stdout[-3:] != b"206" or len(data.stdout) != size + 3:
        raise RuntimeError(f"Expected public range response for {extent}, got {data.stdout[-3:]!r}")
    return data.stdout[:-3]


def read_model(url, model, cache):
    # The directory contains public filenames only. Fetch a complete
    # contiguous pair and verify both CRCs without extracting paths.
    if url not in cache:
        end = read_part(url, None, 22)
        magic, _, _, _, _, length, offset, comment = struct.unpack("<4sHHHHIIH", end)
        if magic != b"PK\x05\x06" or comment != 0:
            raise ValueError("Expected a non-ZIP64 directory")
        central = read_part(url, offset, length)
        cache[url] = (offset, central + end)
    offset, directory = cache[url]
    with ZipFile(io.BytesIO(directory)) as z:
        entries = z.infolist()
        files = [f"BUILDING/{model}/{model}.{ext}" for ext in ("gltf", "bin")]
        records = [z.getinfo(file) for file in files]
        start = min(e.header_offset for e in records)
        stop = min(
            e.header_offset for e in entries if e.header_offset > max(i.header_offset for i in records)
        )
        if any(e.filename not in files for e in entries if start <= e.header_offset < stop):
            raise ValueError("Noncontiguous position and index data")
    data = read_part(url, offset + start, stop - start)

    def decode(record):
        pos = record.header_offset - start
        magic, _, _, codec, _, _, _, _, _, n, extra = struct.unpack_from("<4s5H3I2H", data, pos)
        if magic != b"PK\x03\x04" or codec not in (0, 8) or record.file_size > 65000000:
            raise ValueError("Invalid ZIP member header")
        if data[pos + 30 : pos + 30 + n].decode() != record.filename:
            raise ValueError("Mismatching ZIP entry")
        lo = pos + 30 + n + extra
        buf = data[lo : lo + record.compress_size]
        if codec:
            buf = zlib.decompressobj(-15).decompress(buf, record.file_size + 1)
        if len(buf) != record.file_size or zlib.crc32(buf) != record.CRC:
            raise ValueError("Corrupt public geometry member")
        return buf

    doc, binary = [decode(record) for record in records]
    return json.loads(doc), binary, sha256(doc + binary).hexdigest()


def download(folder):
    folder.mkdir(exist_ok=True, parents=True)
    response = requests.get(
        URL,
        timeout=(10, 45),
        params={
            "f": "json",
            "outFields": "SHEETNO,REVISIONDATE,Format_glTF",
            "inSR": 2326,
            "geometryType": "esriGeometryEnvelope",
            "geometry": "833800,815410,837650,818720",
            "returnGeometry": "false",
        },
    )
    response.raise_for_status()
    sources = {f["attributes"]["SHEETNO"]: f["attributes"] for f in response.json()["features"]}
    cache = {}
    for key, (sheet, model) in ANCHORS.items():
        target = folder / f"{key}.npz"
        if target.exists():
            continue
        row = sources[sheet]
        doc, binary, digest = read_model(row["Format_glTF"], model, cache)
        p, i = decode_gltf(doc, binary)
        if not np.isfinite(p).all() or not len(i) or min(i.ravel()) < 0 or i.max() >= len(p):
            raise ValueError(f"Invalid local mesh {model}")
        np.savez(target, p=p, i=i, sha256=digest, revision=row["REVISIONDATE"], model=model)
        print(key, model, len(i), p.min(axis=0).round(2), p.max(axis=0).round(2), flush=True)
        time.sleep(0.5)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("directory", type=Path)
    download(cli.parse_args().directory)
