"""Prepares a "FREE Concept Car" model by Unity Fan (public domain / CC0, see licenses/LICENSE_LEDGER.md)
for the game: joins it, drops the author's lettering, turns the nose to +Y (glTF -Z), scales it to
`length` metres on the ground, splits the four wheels off by material and corner (origin on each hub,
so the game can spin and steer them), decimates to a web budget and exports an untextured GLB whose
objects are Body, FL, FR, RL, RR.

  Blender -b -P tools/blender/prep_concept_car.py -- <in.glb> <out.glb> <length_m> <body_tris> <wheel_tris> <drop,materials> [extra,wheel,materials]
"""
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
SRC, DST, LENGTH, BODY_TRIS, WHEEL_TRIS = a[0], a[1], float(a[2]), int(a[3]), int(a[4])
DROP = [x for x in a[5].split(",") if x]
WHEEL_KEYS = ["rims", "rubber", "tireProtector", "metal_1.001", "brakeCalipers"] + ([x for x in a[6].split(",") if x] if len(a) > 6 else [])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.join()
car = bpy.context.active_object
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = car.data
names = [m.name for m in me.materials]

bm = bmesh.new()
bm.from_mesh(me)
ylen = max(v.co.y for v in bm.verts) - min(v.co.y for v in bm.verts)
# also drop anything parked well below the ground (some files carry a spare copy of parts down there)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if names[f.material_index] in DROP or f.calc_center_median().z < -0.05 * ylen], context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
# nose: the headlight material sits at the front
head = [f.calc_center_median().y for f in bm.faces if "headlight" in names[f.material_index].lower()]
ys = [v.co.y for v in bm.verts]
mid = (max(ys) + min(ys)) / 2
if sum(head) / len(head) < mid:
    bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, mid, 0)), matrix=Matrix.Rotation(math.pi, 3, 'Z'))
ys = [v.co.y for v in bm.verts]
k = LENGTH / (max(ys) - min(ys))
bmesh.ops.scale(bm, verts=bm.verts, vec=Vector((k, k, k)))
xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, -min(zs))))
bm.to_mesh(me)
bm.free()


def is_wheel(n):
    return any(key in n for key in WHEEL_KEYS)


# split: body / four wheels
def part(name, pick):
    nb = bmesh.new()
    nb.from_mesh(me)
    bmesh.ops.delete(nb, geom=[f for f in nb.faces if not pick(f)], context='FACES')
    m = bpy.data.meshes.new(name)
    nb.to_mesh(m)
    nb.free()
    for mat in me.materials:
        m.materials.append(mat)
    o = bpy.data.objects.new(name, m)
    bpy.context.scene.collection.objects.link(o)
    return o


body = part("Body", lambda f: not is_wheel(names[f.material_index]))
wheels = {}
for name, sx, sy in (("FL", -1, 1), ("FR", 1, 1), ("RL", -1, -1), ("RR", 1, -1)):
    o = part(name, lambda f: is_wheel(names[f.material_index]) and sx * f.calc_center_median().x > 0 and sy * f.calc_center_median().y > 0)
    tyre = [v.co for p in o.data.polygons if "rubber" in names[p.material_index] for v in [o.data.vertices[i] for i in p.vertices]]
    hub = Vector(((max(p.x for p in tyre) + min(p.x for p in tyre)) / 2, (max(p.y for p in tyre) + min(p.y for p in tyre)) / 2, (max(p.z for p in tyre) + min(p.z for p in tyre)) / 2))
    r = (max(p.z for p in tyre) - min(p.z for p in tyre)) / 2
    o.data.transform(Matrix.Translation(-hub))
    o.location = hub
    wheels[name] = (o, hub, r)
    print("WHEEL %s hub (%.3f, %.3f, %.3f) r %.3f tris %d" % (name, hub.x, hub.y, hub.z, r, len(o.data.polygons)))
bpy.data.objects.remove(car, do_unlink=True)


def reduce(o, target, keep_normals=False):
    bpy.context.view_layer.objects.active = o
    ref = None
    if keep_normals:                      # the full-detail surface, with the author's normals, to shade the reduced one
        ref = o.copy()
        ref.data = o.data.copy()
        bpy.context.scene.collection.objects.link(ref)
    bm2 = bmesh.new()
    bm2.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm2, verts=bm2.verts, dist=0.0004)
    bmesh.ops.triangulate(bm2, faces=bm2.faces)
    n = len(bm2.faces)
    bm2.to_mesh(o.data)
    bm2.free()
    if n > target:
        d = o.modifiers.new("dec", 'DECIMATE')
        d.ratio = target / n
        d.use_collapse_triangulate = True
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=d.name)
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(42.0))
    if ref is not None:
        # Collapsing 5 triangles into 1 leaves the panels faceted under a glossy paint; taking each
        # corner's normal from the original surface makes the reduced body shade like the original.
        dt = o.modifiers.new("normals", 'DATA_TRANSFER')
        dt.object = ref
        dt.use_loop_data = True
        dt.data_types_loops = {'CUSTOM_NORMAL'}
        dt.loop_mapping = 'POLYINTERP_NEAREST'
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=dt.name)
        bpy.data.objects.remove(ref, do_unlink=True)
    print("REDUCED", o.name, n, "->", len(o.data.polygons))


reduce(body, BODY_TRIS, True)
for name, (o, hub, r) in wheels.items():
    reduce(o, WHEEL_TRIS)
# no textures in the export (tyre lettering etc.): colours only
for m in bpy.data.materials:
    if m.node_tree:
        for n in [n for n in m.node_tree.nodes if n.type == 'TEX_IMAGE']:
            m.node_tree.nodes.remove(n)
xs = [v.co.x for v in body.data.vertices]; zs = [v.co.z for v in body.data.vertices]
print("BODY width %.3f height %.3f" % (max(xs) - min(xs), max(zs)))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=DST, export_format='GLB', export_yup=True, export_image_format='NONE')
print("EXPORTED", DST)
