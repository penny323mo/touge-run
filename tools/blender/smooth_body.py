# Rounds off a low-poly car body for the game: welds the split vertices, creases the real panel
# breaks (sharp edges, material borders, open edges) and applies Catmull-Clark subdivision, so the
# curved panels stop showing facets while window lines, lamps and sills stay crisp. Wheels untouched.
#   Blender -b -P tools/blender/smooth_body.py -- <in.glb> <out.glb> [crease_angle_deg] [levels] [relax_iterations]
import bpy, bmesh, sys, math

args = sys.argv[sys.argv.index("--") + 1:]
src, dst = args[0], args[1]
crease_deg = float(args[2]) if len(args) > 2 else 50.0
levels = int(args[3]) if len(args) > 3 else 2
relax = int(args[4]) if len(args) > 4 else 0

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in [o for o in bpy.data.objects if o.type == 'MESH' and "Wheel" not in o.name]:
    bpy.context.view_layer.objects.active = o
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    layer = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
    sharp = math.radians(crease_deg)
    hard = 0
    for e in bm.edges:
        c = 0.0
        if len(e.link_faces) != 2:
            c = 1.0
        else:
            f0, f1 = e.link_faces
            if f0.material_index != f1.material_index or e.calc_face_angle(0.0) > sharp:
                c = 1.0
        e[layer] = c
        hard += c > 0
    bm.to_mesh(o.data)
    bm.free()
    m = o.modifiers.new("Subsurf", 'SUBSURF')
    m.levels = levels
    m.render_levels = levels
    m.use_creases = True
    m.boundary_smooth = 'PRESERVE_CORNERS'
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier=m.name)
    if relax > 0:
        # The source is triangulated unevenly, so subdivision alone leaves ripples in the panels.
        # Relax the surface (volume kept), with the creased panel breaks pinned in place.
        bm = bmesh.new()
        bm.from_mesh(o.data)
        cl = bm.edges.layers.float.get("crease_edge")
        pinned = set()
        if cl is not None:
            for e in bm.edges:
                if e[cl] > 0.5:
                    pinned.update(v.index for v in e.verts)
        bm.free()
        vg = o.vertex_groups.new(name="free")
        vg.add([v.index for v in o.data.vertices if v.index not in pinned], 1.0, 'REPLACE')
        lm = o.modifiers.new("Relax", 'LAPLACIANSMOOTH')
        lm.iterations = relax
        lm.lambda_factor = 0.6
        lm.use_volume_preserve = True
        lm.use_normalized = True
        lm.vertex_group = "free"
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=lm.name)
    print("SMOOTHED", o.name, "creased edges", hard, "faces", len(o.data.polygons))
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB')
