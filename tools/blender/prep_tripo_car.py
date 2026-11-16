"""Prepares a single-mesh AI-generated car (Tripo export: body and wheels fused in one mesh, one
texture) for the game: turns it nose to +Y (glTF -Z), scales it to `length` metres with the lowest point on
the ground, takes the four wheels (hub positions measured on a side view), cuts each one out of the body into its own object with its origin
on the hub (so the game can spin and steer it), shrinks the texture, and exports a GLB.

  Blender -b -P tools/blender/prep_tripo_car.py -- <in.glb> <out.glb> <length_m> <texture_px> <inner_x_m> <front_y,rear_y,front_r,rear_r>
"""
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
SRC, DST, LENGTH = a[0], a[1], float(a[2])
TEX = int(a[3]) if len(a) > 3 else 2048

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
car = bpy.context.active_object
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
me = car.data

# longest horizontal axis = length; the wing (highest point) marks the rear
xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]
along_x = (max(xs) - min(xs)) >= (max(ys) - min(ys))
if not along_x:
    me.transform(Matrix.Rotation(math.radians(90), 4, 'Z'))
top = max(me.vertices, key=lambda v: v.co.z)
if top.co.x > 0:                                   # wing at +X: the nose is at -X; turn it round
    me.transform(Matrix.Rotation(math.pi, 4, 'Z'))
# nose at +X now -> +Y (Blender front, glTF -Z)
me.transform(Matrix.Rotation(math.radians(90), 4, 'Z'))
ys = [v.co.y for v in me.vertices]
k = LENGTH / (max(ys) - min(ys))
me.transform(Matrix.Scale(k, 4))
zs = [v.co.z for v in me.vertices]
me.transform(Matrix.Translation(Vector((0, 0, -min(zs)))))
xs = [v.co.x for v in me.vertices]
me.transform(Matrix.Translation(Vector((-(max(xs) + min(xs)) / 2, 0, 0))))

# The wheels are fused into the body and neither round nor centred well enough to spin. They are cut
# away here (everything inside each wheel's cylinder, outboard of INNER) and the game fits separate,
# true wheels at the same hubs. Hub positions and radii were measured on a side view of the scaled model.
half_w = max(abs(v.co.x) for v in me.vertices)
yf, yr, rf, rr = (float(x) for x in a[5].split(","))
INNER = float(a[4])
black = bpy.data.materials.new("Black")
black.diffuse_color = (0.02, 0.02, 0.02, 1.0)
me.materials.append(black)
for sx in (-1.0, 1.0):
    for cy, r in ((yf, rf), (yr, rr)):
        depth = half_w - INNER + 0.4
        bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=r * 1.02, depth=depth, location=(sx * (INNER + depth / 2), cy, r), rotation=(0.0, math.pi / 2, 0.0))
        cut = bpy.context.active_object
        cut.data.materials.append(black)
        bpy.context.view_layer.objects.active = car
        b = car.modifiers.new("arch", "BOOLEAN")
        b.operation = "DIFFERENCE"
        b.object = cut
        b.solver = "EXACT"
        b.material_mode = "TRANSFER"
        with bpy.context.temp_override(object=car, active_object=car):
            bpy.ops.object.modifier_apply(modifier="arch")
        bpy.data.objects.remove(cut, do_unlink=True)
me = car.data
me.transform(Matrix.Translation(Vector((0, -(yf + yr) / 2, 0))))      # origin midway between the axles
print("WHEELS cut; hubs front y %.3f rear y %.3f; half width %.3f; materials %s" % (yf - (yf + yr) / 2, yr - (yf + yr) / 2, half_w, [m.name for m in me.materials]))
car.name = "Body"
me.name = "Body"
for p in me.polygons:
    p.use_smooth = True

# texture: shrink for the web (the source is 4096 px)
for img in bpy.data.images:
    if img.size[0] > TEX:
        img.scale(TEX, TEX)
        img.file_format = 'JPEG'
for m in bpy.data.materials:
    if m.name != "Black":
        m.name = "Textured"
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=DST, export_format='GLB', export_yup=True, export_image_format='JPEG', export_jpeg_quality=88)
print("EXPORTED", DST)
