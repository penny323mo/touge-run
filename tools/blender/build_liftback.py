"""Models the tofu car body in Blender: an ORIGINAL boxy 1980s three-door liftback (long flat bonnet,
upright screen, glass hatch, round wheel arches). A control cage is skinned from cross sections,
smoothed with a subdivision surface, the wheel arches are cut with booleans, and lamps / bumpers /
mirrors are added as bevelled blocks. No third-party mesh, no badges, not a copy of any maker's car.

  ../_toolchain/blender-5.3.0/Blender.app/Contents/MacOS/Blender -b --python tools/blender/build_liftback.py -- <out.glb>

Model space here: x = right, z_model = along the car (front negative), y_model = up.
Blender space: X = x, Y = -z_model (front = +Y), Z = up  ->  glTF: front = -Z, as the game expects.
"""
import bpy, bmesh, sys, math
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
HALF_W, AXLE, WHEEL_R = 0.815, 1.2, 0.307
TOP = [(-2.10, 0.63), (-2.04, 0.69), (-1.00, 0.845), (-0.82, 0.89), (-0.18, 1.30), (0.62, 1.30), (1.70, 0.99), (2.06, 0.96), (2.10, 0.93)]
WIDTH = [(-2.10, 0.88), (-1.85, 0.975), (-1.2, 1.0), (1.3, 1.0), (2.10, 0.93)]
STATIONS = [-2.10, -2.04, -1.75, -1.30, -0.95, -0.82, -0.70, -0.18, -0.10, 0.22, 0.30, 0.62, 1.00, 1.38, 1.60, 1.70, 1.76, 2.06, 2.10]
CABIN = (-0.70, 1.70)
SIDE_GLASS = [(-0.70, -0.18), (-0.18, -0.10), (-0.10, 0.22), (0.30, 0.62), (0.62, 1.00), (1.00, 1.38)]
SCREEN = (-0.70, -0.18)
HATCH = (0.62, 1.60)


def keys(k, z):
    if z <= k[0][0]:
        return k[0][1]
    for (z0, v0), (z1, v1) in zip(k, k[1:]):
        if z <= z1:
            return v0 + (v1 - v0) * (z - z0) / (z1 - z0)
    return k[-1][1]


def half(z):
    w = HALF_W * keys(WIDTH, z)
    top = keys(TOP, z)
    yb = 0.20 if abs(z) < 1.9 else 0.27
    if CABIN[0] - 1e-6 <= z <= CABIN[1] + 1e-6:
        belt = 0.86 + 0.04 * (z + 0.82) / 2.9
        belt = min(belt, top - 0.035)
        wr = w * 0.80
        up = [(w - 0.012, belt), (w - 0.03, belt + 0.03), (wr + 0.025, top - 0.035), (wr, top), (wr * 0.55, top + 0.02), (0.0, top + 0.026)]
    else:
        up = [(w - 0.012, top - 0.11), (w - 0.035, top - 0.06), (w - 0.075, top - 0.022), (w - 0.13, top), (w * 0.5, top + 0.012), (0.0, top + 0.015)]
    pts = [(0.0, yb), (w * 0.80, yb), (w * 0.975, yb + 0.07), (w, 0.50), (w, 0.70)] + up
    return [Vector((x, -z, y)) for x, y in pts]          # -> Blender coords


def ring(z):
    h = half(z)
    return h + [Vector((-p.x, p.y, p.z)) for p in h[-2:0:-1]]


def mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1.0)
    return m


bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {n: mat(n, c) for n, c in [("White", (0.86, 0.86, 0.84)), ("Windows", (0.03, 0.035, 0.045)), ("Black", (0.03, 0.03, 0.035)),
                                   ("Headlights", (0.95, 0.93, 0.85)), ("TailLights", (0.8, 0.05, 0.03)), ("Grey", (0.42, 0.43, 0.45)),
                                   ("LampGlass", (0.8, 0.82, 0.84)), ("TailRed", (0.32, 0.02, 0.02)), ("Amber", (0.75, 0.38, 0.05))]}
ORDER = list(MATS.keys())

# ---- body cage ----
bm = bmesh.new()
crease = bm.edges.layers.float.new("crease_edge")
rings = [[bm.verts.new(p) for p in ring(z)] for z in STATIONS]
N = len(rings[0])                     # 20
HALF_N = 11


def half_index(k):
    return k if k < HALF_N else N - k


def in_spans(z0, z1, spans):
    return any(a - 1e-6 <= z0 and z1 <= b + 1e-6 for a, b in spans)


for i in range(len(STATIONS) - 1):
    z0, z1 = STATIONS[i], STATIONS[i + 1]
    for k in range(N):
        k2 = (k + 1) % N
        f = bm.faces.new([rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]])
        lo = min(half_index(k), half_index(k2))
        m = "White"
        if lo == 6 and in_spans(z0, z1, SIDE_GLASS):
            m = "Windows"
        if lo == 6 and in_spans(z0, z1, [(0.22, 0.30)]):
            m = "Black"                                     # B-pillar
        if lo >= 8 and (in_spans(z0, z1, [SCREEN]) or in_spans(z0, z1, [HATCH])):
            m = "Windows"
        f.material_index = ORDER.index(m)
front_cap = bm.faces.new(list(reversed(rings[0])))
rear_cap = bm.faces.new(rings[-1])
bm.normal_update()
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
# creases keep the box of the era: end faces, sills, the belt line and the roof edge stay defined
for e in bm.edges:
    a, b = e.verts
    if abs(a.co.y - b.co.y) < 1e-6 and abs(abs(a.co.y) - 2.10) < 1e-3:
        e[crease] = 0.75                                    # nose / tail outline
for r in rings:
    for k in range(N):
        pass
for i in range(len(STATIONS) - 1):
    for k in range(N):
        hi = half_index(k)
        e = bm.edges.get((rings[i][k], rings[i + 1][k]))
        if e is None:
            continue
        if hi in (1, 2):
            e[crease] = 0.55                                # sill
        elif hi == 5:
            e[crease] = 0.6                                 # belt line
        elif hi == 8:
            e[crease] = 0.5                                 # roof / bonnet edge
        elif hi == 3:
            e[crease] = 0.35
for i in (5, 7, 11, 15):                                    # cowl, roof front, roof rear, hatch foot: keep the 80s angles
    for k in range(N):
        e = bm.edges.get((rings[i][k], rings[i][(k + 1) % N]))
        if e is not None and half_index(k) >= 5:
            e[crease] = max(e[crease], 0.45)
me = bpy.data.meshes.new("Body")
bm.to_mesh(me)
bm.free()
body = bpy.data.objects.new("Body", me)
bpy.context.scene.collection.objects.link(body)
for n in ORDER:
    me.materials.append(MATS[n])
bpy.context.view_layer.objects.active = body
body.select_set(True)
sub = body.modifiers.new("sub", "SUBSURF")
sub.levels = 2
sub.render_levels = 2
bpy.ops.object.modifier_apply(modifier="sub")

# ---- wheel arches ----
for s in (1.0, -1.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=WHEEL_R + 0.065, depth=HALF_W * 2 + 0.6, location=(0.0, s * AXLE, WHEEL_R + 0.01), rotation=(0.0, math.pi / 2, 0.0))
    cut = bpy.context.active_object
    cut.data.materials.append(MATS["Black"])
    bpy.context.view_layer.objects.active = body
    b = body.modifiers.new("arch", "BOOLEAN")
    b.operation = "DIFFERENCE"
    b.object = cut
    b.solver = "EXACT"
    try:
        b.material_mode = "TRANSFER"
    except Exception:
        pass
    bpy.ops.object.modifier_apply(modifier="arch")
    bpy.data.objects.remove(cut, do_unlink=True)


# ---- details: bevelled blocks ----
def block(name, m, centre_model, size_model, bevel=0.012):
    cx, cy, cz = centre_model          # model: x, up, along
    sx, sy, sz = size_model
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, -cz, cy))
    o = bpy.context.active_object
    o.name = name
    o.scale = (sx, sz, sy)
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0.0:
        bv = o.modifiers.new("bev", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bpy.ops.object.modifier_apply(modifier="bev")
    o.data.materials.append(MATS[m])
    return o


parts = []
parts.append(block("BumperF", "Black", (0, 0.36, -2.085), (1.50, 0.16, 0.13), 0.03))
parts.append(block("BumperR", "Black", (0, 0.40, 2.085), (1.56, 0.16, 0.13), 0.03))
parts.append(block("Grille", "Black", (0, 0.545, -2.098), (0.62, 0.10, 0.03), 0.006))
parts.append(block("TailPanel", "Black", (0, 0.76, 2.098), (1.50, 0.15, 0.03), 0.006))      # full-width dark panel, lamps set into it
parts.append(block("AirDam", "Black", (0, 0.255, -2.03), (1.44, 0.09, 0.10), 0.02))
parts.append(block("Plate", "Grey", (0, 0.40, 2.152), (0.36, 0.11, 0.01), 0.0))
parts.append(block("Lip", "Black", (0, 1.005, 1.69), (1.16, 0.025, 0.13), 0.008))
for s in (1.0, -1.0):
    parts.append(block("LampBezel", "Black", (s * 0.52, 0.545, -2.094), (0.38, 0.13, 0.03), 0.006))
    parts.append(block("Lamp", "LampGlass", (s * 0.52, 0.545, -2.101), (0.31, 0.085, 0.03), 0.01))
    parts.append(block("Indicator", "Amber", (s * 0.60, 0.40, -2.152), (0.16, 0.04, 0.01), 0.0))
    parts.append(block("TailOuter", "TailRed", (s * 0.60, 0.76, 2.106), (0.25, 0.10, 0.03), 0.008))
    parts.append(block("TailAmber", "Amber", (s * 0.405, 0.76, 2.106), (0.12, 0.10, 0.03), 0.008))
    parts.append(block("TailClear", "LampGlass", (s * 0.305, 0.76, 2.106), (0.06, 0.10, 0.03), 0.008))
    parts.append(block("Handle", "Black", (s * (HALF_W - 0.006), 0.80, 0.12), (0.014, 0.022, 0.11), 0.004))
    parts.append(block("Mirror", "White", (s * (HALF_W + 0.055), 0.93, -0.64), (0.11, 0.08, 0.06), 0.015))
    parts.append(block("Trim", "Black", (s * (HALF_W + 0.004), 0.50, 0.0), (0.012, 0.035, 1.62), 0.0))      # side moulding between the arches

bpy.ops.object.select_all(action="DESELECT")
for o in parts + [body]:
    o.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body = bpy.context.active_object
me = body.data
for p in me.polygons:
    p.use_smooth = True
try:
    me.set_sharp_from_angle(angle=math.radians(38.0))
except Exception as ex:
    print("set_sharp_from_angle unavailable:", ex)
print("BODY tris ~", sum(len(p.vertices) - 2 for p in me.polygons), "materials", [m.name for m in me.materials])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
print("EXPORTED", OUT)
