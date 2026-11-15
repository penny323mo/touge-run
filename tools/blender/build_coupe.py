"""Models the SPORT COUPE body in Blender: an ORIGINAL low two-door fastback (long bonnet with raised
front wings, wide rear hips, curved glasshouse with tumblehome, short tail). Same method as the tofu
car (build_liftback.py): a control cage skinned from cross sections, smoothed with a subdivision
surface, wheel arches cut with booleans, lamps and trim added as bevelled blocks. No third-party
mesh, no badges, not a copy of any maker's car.

  ../_toolchain/blender-5.3.0/Blender.app/Contents/MacOS/Blender -b --python tools/blender/build_coupe.py -- <out.glb>

Model space: x = right, z_model = along the car (front negative), y_model = up.
Blender space: X = x, Y = -z_model (front = +Y), Z = up  ->  glTF: front = -Z, as the game expects.
"""
import bpy, bmesh, sys, math
from mathutils import Vector

OUT = sys.argv[sys.argv.index("--") + 1]
HALF_W, AXLE, WHEEL_R = 0.885, 1.34, 0.30
NOSE, TAIL = -2.16, 2.16
# centreline height of the upper surface along the car
TOP = [(-2.16, 0.47), (-2.10, 0.545), (-1.95, 0.605), (-1.6, 0.675), (-1.0, 0.775), (-0.78, 0.80), (-0.40, 1.03), (-0.06, 1.215),
       (0.40, 1.225), (0.80, 1.16), (1.15, 1.07), (1.50, 0.955), (1.75, 0.925), (2.0, 0.915), (2.10, 0.905), (2.16, 0.84)]
# half width as a fraction of HALF_W: narrow nose, front wings, waist, wide rear hips, tucked tail
WIDTH = [(-2.16, 0.80), (-2.0, 0.90), (-1.6, 0.965), (-1.36, 0.975), (-0.9, 0.95), (-0.3, 0.945), (0.6, 0.975), (1.2, 1.0),
         (1.6, 0.99), (2.0, 0.93), (2.16, 0.88)]
STATIONS = [-2.16, -2.10, -1.95, -1.70, -1.36, -1.00, -0.78, -0.74, -0.40, -0.06, 0.0, 0.05, 0.40, 0.80, 1.15, 1.36, 1.42,
            1.50, 1.75, 2.00, 2.10, 2.16]
CABIN = (-0.78, 1.50)
SIDE_GLASS = [(-0.74, 0.0), (0.05, 1.15)]
SCREEN = (-0.74, -0.06)
BACKLIGHT = (0.40, 1.42)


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
    end = abs(z) > 2.0
    yb = 0.25 if not end else 0.30
    # side heights follow the top line, so the low nose and tail do not fold the section over itself
    hip = min(0.47, yb + (top - yb) * 0.45)
    shoulder = min(0.66, top - 0.13)
    if CABIN[0] - 1e-6 <= z <= CABIN[1] + 1e-6:
        belt = min(0.835 + 0.07 * (z - CABIN[0]) / (CABIN[1] - CABIN[0]), top - 0.03)
        wr = w * 0.74                                        # tumblehome: the glasshouse leans in
        up = [(w * 0.955, belt), (w * 0.925, belt + 0.02), (wr + 0.03, top - 0.045), (wr, top - 0.012), (wr * 0.5, top + 0.01), (0.0, top + 0.016)]
    else:
        # raised front wings either side of a slightly lower bonnet / deck
        up = [(w * 0.96, top - 0.10), (w * 0.93, top - 0.045), (w * 0.86, top - 0.008), (w * 0.74, top + 0.004), (w * 0.38, top - 0.014), (0.0, top - 0.02)]
    pts = [(0.0, yb), (w * 0.84, yb), (w * 0.965, yb + 0.07), (w, hip), (w * 0.99, shoulder)] + up
    return [Vector((x, -z, y)) for x, y in pts]


def ring(z):
    h = half(z)
    return h + [Vector((-p.x, p.y, p.z)) for p in h[-2:0:-1]]


def mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1.0)
    return m


bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {n: mat(n, c) for n, c in [("White", (0.6, 0.62, 0.66)), ("Windows", (0.03, 0.035, 0.045)), ("Black", (0.03, 0.03, 0.035)),
                                   ("Grey", (0.42, 0.43, 0.45)), ("Headlights", (0.9, 0.9, 0.85)), ("TailRed", (0.32, 0.02, 0.02)),
                                   ("Amber", (0.75, 0.38, 0.05))]}
ORDER = list(MATS.keys())

bm = bmesh.new()
crease = bm.edges.layers.float.new("crease_edge")
rings = [[bm.verts.new(p) for p in ring(z)] for z in STATIONS]
N = len(rings[0])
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
        if lo >= 8 and (in_spans(z0, z1, [SCREEN]) or in_spans(z0, z1, [BACKLIGHT])):
            m = "Windows"
        if lo == 0:
            m = "Black"                                     # underside
        if z0 >= -2.10 - 1e-6 and z1 <= -1.70 + 1e-6 and (lo == 5 or (lo == 4 and z1 <= -1.95 + 1e-6)):
            m = "Headlights"                                # swept lamps along the top of the front wings
        if z0 >= 2.00 - 1e-6 and lo in (4, 5):
            m = "TailRed"                                   # tail lamps wrapping round the rear corners
        f.material_index = ORDER.index(m)
# Close each end with two inset rings and a small cap: one big n-gon cap subdivides into a star of
# ripples across the whole nose / tail panel.
def close_end(r, outward, flip, intake):
    c = sum((v.co for v in r), Vector()) / len(r)
    prev = r
    for band, (scale, push) in enumerate(((0.72, 0.012), (0.4, 0.02))):
        inner = [bm.verts.new(c + (v.co - c) * scale + Vector((0.0, outward * push, 0.0))) for v in r]
        for k in range(len(r)):
            k2 = (k + 1) % len(r)
            q = [prev[k], prev[k2], inner[k2], inner[k]]
            f = bm.faces.new(list(reversed(q)) if flip else q)
            lo = min(half_index(k), half_index(k2))
            m = "White"
            if intake and lo <= 1:
                m = "Black"                                 # the lower middle of the nose is the air intake
            if intake and band == 0 and lo in (4, 5):
                m = "Headlights"                            # the lamps wrap from the wing tops round onto the nose
            if not intake and band == 0 and lo in (4, 5):
                m = "TailRed"
            f.material_index = ORDER.index(m)
        prev = inner
    cap = bm.faces.new(list(reversed(prev)) if flip else prev)
    if intake:
        cap.material_index = ORDER.index("Black")


close_end(rings[0], 1.0, True, True)
close_end(rings[-1], -1.0, False, False)
bm.normal_update()
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
# a modern body: soft everywhere, with a few lines kept: sill, shoulder, nose / tail outline
for e in bm.edges:
    a, b = e.verts
    if abs(a.co.y - b.co.y) < 1e-6 and abs(abs(a.co.y) - TAIL) < 1e-3:
        e[crease] = 0.5
for i in range(len(STATIONS) - 1):
    for k in range(N):
        e = bm.edges.get((rings[i][k], rings[i + 1][k]))
        if e is None:
            continue
        hi = half_index(k)
        if hi == 2:
            e[crease] = 0.45                                # sill
        elif hi == 5:
            e[crease] = 0.5                                 # shoulder / belt line
        elif hi == 7:
            e[crease] = 0.3                                 # roof rail
for i in (6, 17):                                           # foot of the screen and of the rear glass
    for k in range(N):
        e = bm.edges.get((rings[i][k], rings[i][(k + 1) % N]))
        if e is not None and half_index(k) >= 6:
            e[crease] = 0.4
# every colour change is a real seam (lamp, glass, intake): keep those lines crisp through the subdivision
for e in bm.edges:
    if len(e.link_faces) == 2 and e.link_faces[0].material_index != e.link_faces[1].material_index:
        e[crease] = max(e[crease], 0.9)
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

for s in (1.0, -1.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=WHEEL_R + 0.06, depth=HALF_W * 2 + 0.6, location=(0.0, s * AXLE, WHEEL_R + 0.01), rotation=(0.0, math.pi / 2, 0.0))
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


def block(name, m, centre_model, size_model, bevel=0.012, yaw=0.0):
    cx, cy, cz = centre_model
    sx, sy, sz = size_model
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, -cz, cy))
    o = bpy.context.active_object
    o.name = name
    o.scale = (sx, sz, sy)
    o.rotation_euler = (0.0, 0.0, yaw)
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    if bevel > 0.0:
        bv = o.modifiers.new("bev", "BEVEL")
        bv.width = bevel
        bv.segments = 3
        bpy.ops.object.modifier_apply(modifier="bev")
    o.data.materials.append(MATS[m])
    return o


parts = []
parts.append(block("Plate", "Grey", (0, 0.52, 2.17), (0.36, 0.11, 0.01), 0.0))
for s in (1.0, -1.0):
    parts.append(block("Mirror", "White", (s * (HALF_W * 0.93 + 0.05), 0.875, -0.6), (0.12, 0.065, 0.07), 0.025))
    parts.append(block("MirrorArm", "Black", (s * (HALF_W * 0.93 - 0.01), 0.85, -0.6), (0.08, 0.02, 0.03), 0.005))
    parts.append(block("Handle", "Black", (s * (HALF_W * 0.968), 0.80, 0.22), (0.012, 0.018, 0.12), 0.004))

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
    me.set_sharp_from_angle(angle=math.radians(40.0))
except Exception as ex:
    print("set_sharp_from_angle unavailable:", ex)
print("BODY tris ~", sum(len(p.vertices) - 2 for p in me.polygons), "materials", [m.name for m in me.materials])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
print("EXPORTED", OUT)
