"""Splits the exported Web .pck into a base pack (loaded at start) and content packs fetched on demand
(game/scripts/core/content_packs.gd): course bakes, prepared car bodies and shared scenery.

  python3 tools/split_pck.py <base.pck> <out_dir> <keep_course_key> [<keep_course_key> ...]

Godot 4.7 pack format 4 (read from an exported file): 112-byte header (magic, format, engine version,
flags=2 relative file base, file_base u64, directory offset u64, reserved), 16-byte aligned file data,
directory at the end: count, then per file: path length (padded to 4), path, offset u64 (from file
base), size u64, md5[16], flags u32. Entries are copied byte for byte; nothing is re-encoded.
Writes <out_dir>/<name>.pck for every content pack and <out_dir>/packs.json ({name: bytes}); the base
pack is rewritten in place without those files.
"""
import json, os, re, struct, sys

HEADER = 112
COURSE = re.compile(r'^game/assets/models/(trk\d\dl?)_[a-z_]+\.(res|json)$')
CAR = re.compile(r'^game/assets/models/cars/(traffic_[ab]|[a-z0-9]+)(?:_shadow)?\.(?:scn|res)$')   # body + its shadow caster
MOTOR = re.compile(r'^game/assets/audio/motors/([a-z0-9]+)\.res$')
TRAFFIC = {'traffic_a', 'traffic_b', 'liftback', 'hatch'}
# RallyStage uses these meshes for both the live showroom and endless stages.
RALLY_TREES = re.compile(r'^game/assets/models/trk02_(trees|trees_b|bushes)\.res$')
# Always move the exported .import and its compressed texture together.
CITY = ('city_roadside.', 'facade002_', 'facade003_', 'facade006_', 'brick_wall_006_', 'rectangular_facade_tiles_02_')
SNOW = ('asphalt_snow_', 'snow_02_')


def group(path, keep):
    if path in ('game/assets/audio/traffic/wake.res', 'game/assets/audio/traffic/clear.res'):
        return 'traffic'
    course = COURSE.match(path)
    if course and course[1] not in keep and not RALLY_TREES.match(path):
        return 'course_' + course[1]
    car = CAR.match(path) or MOTOR.match(path)
    if car:
        return 'traffic' if car[1] in TRAFFIC else 'car_' + car[1]
    if path in ('game/assets/models/shop_signs.res', 'game/assets/models/city_forms.res'):
        return 'city'
    if path.startswith(('.godot/imported/', 'game/assets/textures/')):
        name = os.path.basename(path)
        if name.startswith(CITY):
            return 'city'
        if name.startswith(SNOW):
            return 'snow'
    return None


def read(path):
    d = open(path, 'rb').read()
    assert d[:4] == b'GDPC', 'not a Godot pack'
    fmt, = struct.unpack('<I', d[4:8])
    assert fmt == 4, 'pack format %d not handled' % fmt
    flags, = struct.unpack('<I', d[20:24])
    base, diro = struct.unpack('<QQ', d[24:40])
    assert flags & 2 and base == HEADER, 'unexpected header'
    off = diro
    n, = struct.unpack('<I', d[off:off + 4]); off += 4
    entries = []
    for _ in range(n):
        L, = struct.unpack('<I', d[off:off + 4]); off += 4
        raw_path = d[off:off + L]; off += L
        o, s = struct.unpack('<QQ', d[off:off + 16]); md5 = d[off + 16:off + 32]; off += 32
        fl, = struct.unpack('<I', d[off:off + 4]); off += 4
        entries.append({'path': raw_path.rstrip(b'\0').decode(), 'raw_path': raw_path, 'data': d[base + o:base + o + s], 'md5': md5, 'flags': fl})
    return d[:HEADER], entries


def write(path, header, entries):
    data = bytearray()
    placed = []
    for e in entries:
        while len(data) % 16:
            data += b'\0'
        placed.append((e, len(data)))
        data += e['data']
    while (HEADER + len(data)) % 16:
        data += b'\0'
    diro = HEADER + len(data)
    dirb = bytearray(struct.pack('<I', len(entries)))
    for e, o in placed:
        dirb += struct.pack('<I', len(e['raw_path'])) + e['raw_path'] + struct.pack('<QQ', o, len(e['data'])) + e['md5'] + struct.pack('<I', e['flags'])
    h = bytearray(header)
    h[32:40] = struct.pack('<Q', diro)
    with open(path, 'wb') as f:
        f.write(h); f.write(data); f.write(dirb)
    return os.path.getsize(path)


def main():
    src, out, keep = sys.argv[1], sys.argv[2], set(sys.argv[3:])
    header, entries = read(src)
    # Reject an accidental nested export before writing any pack. Filtering
    # here would leave its imported textures under .godot/imported/.
    for entry in entries:
        if entry['path'].startswith('build/'):
            raise SystemExit('Unexpected build output in game pack: ' + entry['path'])
    groups, base = {}, []
    for e in entries:
        name = group(e['path'], keep)
        if name:
            groups.setdefault(name, []).append(e)
        else:
            base.append(e)
    os.makedirs(out, exist_ok=True)
    sizes = {}
    for name, es in sorted(groups.items()):
        sizes[name] = write(os.path.join(out, name + '.pck'), header, es)
    before = os.path.getsize(src)
    after = write(src, header, base)
    json.dump(sizes, open(os.path.join(out, 'packs.json'), 'w'), indent=1, sort_keys=True)
    print('base pack %.1f MB -> %.1f MB; %d content packs, %.1f MB' % (before / 1e6, after / 1e6, len(sizes), sum(sizes.values()) / 1e6))


if __name__ == '__main__':
    main()
