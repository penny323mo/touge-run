"""Prepares a low-poly car that is coloured from a palette texture (one mesh "Car" + four wheel
meshes) for the game: turns the nose to +Y (glTF -Z), scales it to `length` metres on the ground with
the origin midway between the axles, removes the maker's lettering (tiny separate islands at the nose
and tail), and splits the body by palette colour family so the game can repaint it:
  family (row 0, left)  -> material "White"   (the body paint)
  family (row 1, left)  -> material "Windows"
  everything else       -> material "Textured" (keeps the palette colours: black sills, lamps, trim)
Wheels become FL / FR / RL / RR with their origin on the hub. The palette image is not embedded.

  Blender -b -P tools/blender/prep_palette_car.py -- <in.glb> <out.glb> <length_m>
"""
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
SRC, DST, LENGTH = a[0], a[1], float(a[2])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
for o in [o for o in bpy.data.objects if o.type != 'MESH']:
    if o.type == 'CAMERA':
        bpy.data.objects.remove(o, do_unlink=True)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
car = bpy.data.objects["Car"]
wheels = [o for o in meshes if o.name.startswith("Wheel")]

# nose: the windscreen (palette row 1) sits in the front half... simpler and certain for this layout:
# the bonnet is longer than the boot, so the cabin glass centre lies behind the middle of the car.
ys = [v.co.y for v in car.data.vertices]
mid = (max(ys) + min(ys)) / 2
uvl = car.data.uv_layers.active.data
glass_y = []
for p in car.data.polygons:
    u = sum((uvl[i].uv for i in p.loop_indices), Vector((0, 0))) / len(p.loop_indices)
    if int((1 - u.y) * 8) == 1 and int(u.x * 8) < 4:
        glass_y.append(p.center.y)
front_sign = -1.0 if sum(glass_y) / len(glass_y) > mid else 1.0        # glass behind the middle -> nose is the other way
k = LENGTH / (max(ys) - min(ys))
xs = [v.co.x for v in car.data.vertices]
zmin = min(v.co.z for o in wheels for v in o.data.vertices)
wy = [sum((v.co.y for v in o.data.vertices)) / len(o.data.vertices) for o in wheels]
axle_mid = (max(wy) + min(wy)) / 2
T = Matrix.Scale(k, 4) @ (Matrix.Rotation(math.pi, 4, 'Z') if front_sign < 0 else Matrix.Identity(4)) @ Matrix.Translation(Vector((-(max(xs) + min(xs)) / 2, -axle_mid, -zmin)))
for o in meshes:
    o.data.transform(T)

# ---- body ----
bm = bmesh.new()
bm.from_mesh(car.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
bm.faces.ensure_lookup_table()
# lettering: islands no bigger than 4 cm at the very nose / tail
seen = set()
kill = []
ymax = max(v.co.y for v in bm.verts); ymin = min(v.co.y for v in bm.verts)
for f in bm.faces:
    if f.index in seen:
        continue
    stack = [f]; seen.add(f.index); isl = []
    while stack:
        g = stack.pop(); isl.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index); stack.append(h)
    pts = [v.co for g in isl for v in g.verts]
    size = max(max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3))
    cy = sum(p.y for p in pts) / len(pts)
    if size < 0.04 and (cy > ymax - 0.25 or cy < ymin + 0.25):
        kill += isl
print("LETTERING faces removed", len(kill))
bmesh.ops.delete(bm, geom=kill, context='FACES')
uv = bm.loops.layers.uv.active
MATS = {}
for n, c in (("White", (0.8, 0.8, 0.8, 1)), ("Windows", (0.03, 0.04, 0.05, 1)), ("Textured", (1, 1, 1, 1))):
    m = bpy.data.materials.new(n); m.diffuse_color = c; MATS[n] = m
car.data.materials.clear()
for n in ("White", "Windows", "Textured"):
    car.data.materials.append(MATS[n])
count = [0, 0, 0]
for f in bm.faces:
    u = sum((l[uv].uv for l in f.loops), Vector((0, 0))) / len(f.loops)
    row, fam = int((1 - u.y) * 8), int(u.x * 8) // 4
    f.material_index = 0 if (row == 0 and fam == 0) else (1 if (row == 1 and fam == 0) else 2)
    f.smooth = True
    count[f.material_index] += 1
bm.to_mesh(car.data)
bm.free()
car.data.set_sharp_from_angle(angle=math.radians(35.0))
car.name = "Body"
print("BODY faces White/Windows/Textured", count)
side = [abs(v.co.x) for v in car.data.vertices if 0.55 < v.co.z < 0.8 and -0.6 < v.co.y < 0.4]
zs = [v.co.z for v in car.data.vertices]
print("BODY door plane x %.3f  height %.3f  half width overall %.3f" % (max(side), max(zs), max(abs(v.co.x) for v in car.data.vertices)))

# ---- wheels ----
for o in wheels:
    vs = [v.co for v in o.data.vertices]
    hub = Vector(((max(p.x for p in vs) + min(p.x for p in vs)) / 2, (max(p.y for p in vs) + min(p.y for p in vs)) / 2, (max(p.z for p in vs) + min(p.z for p in vs)) / 2))
    r = (max(p.z for p in vs) - min(p.z for p in vs)) / 2
    o.data.transform(Matrix.Translation(-hub))
    o.location = hub
    o.name = ("F" if hub.y > 0 else "R") + ("L" if hub.x < 0 else "R")
    o.data.materials.clear()
    o.data.materials.append(MATS["Textured"])
    print("WHEEL %s hub (%.3f, %.3f, %.3f) r %.3f" % (o.name, hub.x, hub.y, hub.z, r))
for img in list(bpy.data.images):
    bpy.data.images.remove(img)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=DST, export_format='GLB', export_yup=True, export_image_format='NONE')
print("EXPORTED", DST)
