"""Prepares a Poly Haven prop (CC0 photoscan) as a light street prop: joins it (or keeps only the
named objects), decimates to a triangle budget, shrinks the colour texture, drops the other maps and
exports a GLB standing on the ground at the origin.
  Blender -b -P tools/blender/prep_prop.py -- <in.gltf> <out.glb> <tris> <texture_px> [exact,object,names]
"""
import bpy, sys
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
SRC, DST, TRIS, TEX = a[0], a[1], int(a[2]), int(a[3])
KEEP = [x for x in a[4].split(",") if x] if len(a) > 4 else []
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
print("OBJECTS", [(o.name, len(o.data.polygons)) for o in meshes])
if KEEP:
    for o in [o for o in meshes if o.name not in KEEP]:
        bpy.data.objects.remove(o, do_unlink=True)
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
if len(meshes) > 1:
    bpy.ops.object.join()
o = bpy.context.active_object
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
n = sum(len(p.vertices) - 2 for p in o.data.polygons)
if n > TRIS:
    d = o.modifiers.new("dec", 'DECIMATE')
    d.ratio = TRIS / n
    bpy.ops.object.modifier_apply(modifier=d.name)
xs = [v.co.x for v in o.data.vertices]; ys = [v.co.y for v in o.data.vertices]; zs = [v.co.z for v in o.data.vertices]
o.data.transform(Matrix.Translation(Vector((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, -min(zs)))))
for m in bpy.data.materials:
    if not m.node_tree:
        continue
    bsdf = next((x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'), None)
    for name in ("Normal", "Roughness", "Metallic"):
        for l in list(bsdf.inputs[name].links):
            m.node_tree.links.remove(l)
    bsdf.inputs["Roughness"].default_value = 0.7
    bsdf.inputs["Metallic"].default_value = 0.0
for img in bpy.data.images:
    if img.size[0] > TEX:
        img.scale(TEX, TEX)
        img.file_format = 'PNG'      # Godot fails to read the JPEGs Blender embeds
print("PROP tris", sum(len(p.vertices) - 2 for p in o.data.polygons), "size", [round(max(c) - min(c), 2) for c in (xs, ys, zs)])
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=DST, export_format='GLB', export_yup=True, export_image_format='NONE')
