"""Ferramentas de pintura do InkWar que não existem nos pacotes: rolo, trincha (pincel largo) e balde.
Origem de cada uma na empunhadura; a frente é -Y no Blender (vira +Z no glTF/Godot).
Materiais: Tool_Grip, Tool_Metal, Tool_Wood, Tool_Ink (cor do time, aplicada no Godot).
Uso: python3 -I build_tools.py <pasta_de_saida>
"""
import sys, math
import bpy, bmesh

OUT = sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(n):
    return bpy.data.materials.get(n) or bpy.data.materials.new(n)


def finish(o, m, bevel=0.0, smooth=True):
    o.data.materials.append(mat(m))
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o


def cyl(r, d, loc, rot=(0, 0, 0), v=24, name="c"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=v, radius=r, depth=d, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    return o


def cube(sx, sy, sz, loc, name="b"):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.scale = (sx, sy, sz)
    o.name = name
    bpy.ops.object.transform_apply(scale=True)
    return o


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:
        for m in list(o.modifiers):
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    r = bpy.context.active_object
    r.name = name
    return r


H = math.pi / 2
# ---------- Rolo: cabo curto, haste em S e rolo largo à frente, rente ao chão ----------
parts = []
parts.append(finish(cyl(0.022, 0.16, (0, 0, 0), (0, 0, 0), name="grip"), "Tool_Grip", 0.004))
parts.append(finish(cyl(0.009, 0.56, (0, -0.225, -0.235), (math.radians(123.5), 0, 0), 12, "rod"), "Tool_Metal"))
parts.append(finish(cyl(0.009, 0.34, (0, -0.43, -0.39), (0, H, 0), 12, "axle"), "Tool_Metal"))
r = finish(cyl(0.075, 0.42, (0, -0.47, -0.4), (0, H, 0), 32, "roller"), "Tool_Ink", 0.01)
parts.append(r)
for s in (-1, 1):
    parts.append(finish(cyl(0.08, 0.02, (s * 0.22, -0.47, -0.4), (0, H, 0), 32, "cap"), "Tool_Grip", 0.004))
rolo = join(parts, "Rolo")

# ---------- Trincha: cabo de madeira, virola de metal e cerdas largas ----------
parts = []
parts.append(finish(cyl(0.02, 0.22, (0, -0.06, 0), (H, 0, 0), 16, "handle"), "Tool_Wood", 0.004))
parts.append(finish(cube(0.13, 0.05, 0.035, (0, -0.2, 0), "ferrule"), "Tool_Metal", 0.006))
br = finish(cube(0.12, 0.12, 0.03, (0, -0.29, 0), "bristle"), "Tool_Ink", 0.008)
# afina a ponta das cerdas
bm = bmesh.new(); bm.from_mesh(br.data)
for v in bm.verts:
    if v.co.y < -0.3:
        v.co.z *= 0.35
bm.to_mesh(br.data); bm.free()
parts.append(br)
trincha = join(parts, "Trincha")

# ---------- Balde: lata de metal com alça e tinta dentro ----------
parts = []
bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.1, radius2=0.12, depth=0.2, location=(0, -0.05, -0.2), end_fill_type="NOTHING")
pail = bpy.context.active_object
sol = pail.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.008
parts.append(finish(pail, "Tool_Metal"))
parts.append(finish(cyl(0.1, 0.004, (0, -0.05, -0.3), (0, 0, 0), 32, "bottom"), "Tool_Metal"))
parts.append(finish(cyl(0.112, 0.01, (0, -0.05, -0.12), (0, 0, 0), 32, "ink"), "Tool_Ink"))
bpy.ops.mesh.primitive_torus_add(major_radius=0.12, minor_radius=0.007, location=(0, -0.05, -0.1), rotation=(0, H, 0))
handle = bpy.context.active_object
bm = bmesh.new(); bm.from_mesh(handle.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.005 + 0 and False], context="VERTS")
bm.to_mesh(handle.data); bm.free()
parts.append(finish(handle, "Tool_Grip"))
balde = join(parts, "Balde")

for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT + "/tools.glb", export_format="GLB", export_image_format="NONE", export_apply=True)
print("OK", [o.name for o in bpy.data.objects])
