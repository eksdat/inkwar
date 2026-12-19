"""Monta os personagens do InkWar a partir dos pacotes CC0 da Quaternius.

Corpo base + cabelos (Universal Base Characters) + roupas geradas a partir do próprio corpo
(com os mesmos pesos de osso) + tanque de tinta nas costas + animações (Universal Animation Library).
Saída: um .glb por corpo, sem imagens (o Godot aplica os materiais).

Uso: python3 -I build_matiz.py <pasta_de_saida>
"""
import sys, math
import bpy, bmesh
from mathutils import Vector

OUT = sys.argv[-1]
ROOT = "/home/claude/packs/Universal_Base_CharactersStandard/Universal Base Characters[Standard]/"
BASE = ROOT + "Base Characters/Godot - UE/"
HAIR = ROOT + "Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)/"
UAL = "/home/claude/packs/Universal_Animation_LibraryStandard/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"

ANIMS = ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Jump_Start", "Jump_Loop", "Jump_Land",
         "Pistol_Idle_Loop", "Pistol_Aim_Neutral", "Pistol_Aim_Up", "Pistol_Aim_Down", "Pistol_Shoot",
         "Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Roll", "Death01", "Hit_Chest", "Dance_Loop", "Interact"]
HAIRS = ["Hair_Buns", "Hair_Long", "Hair_SimpleParted", "Hair_Buzzed", "Hair_BuzzedFemale", "Hair_Beard"]
HEAD_SCALE = 1.14


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def kill(objs):
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)


def dominant(mesh_obj):
    names = {g.index: g.name for g in mesh_obj.vertex_groups}
    dom = {}
    wts = {}
    for v in mesh_obj.data.vertices:
        best, bw = None, -1.0
        d = {}
        for g in v.groups:
            d[names[g.group]] = g.weight
            if g.weight > bw:
                best, bw = names[g.group], g.weight
        dom[v.index] = best
        wts[v.index] = d
    return dom, wts


def garment(body, name, pred, offset, mat, hem=0.0, solid=0.004, sole=False, smooth=0):
    """Copia as faces do corpo que satisfazem pred(vert), afasta pela normal e devolve o objeto."""
    dom, _ = dominant(body)
    ob = body.copy()
    ob.data = body.data.copy()
    ob.name = name
    ob.data.name = name
    bpy.context.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    keep = [f for f in bm.faces if all(pred(v.index, v.co, dom[v.index]) for v in f.verts)]
    kset = set(keep)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in kset], context="FACES_ONLY")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    boundary = set()
    for e in bm.edges:
        if len(e.link_faces) == 1:
            boundary.update(e.verts)
    shift = {}
    for v in bm.verts:
        n = v.normal.copy()
        o = offset + (hem if v in boundary else 0.0)
        shift[v] = n * o
    for v, s in shift.items():
        v.co += s
    # borda: alisa o contorno em degraus (sobra da seleção por faces) com Taubin, que não encolhe o laço
    bnb = {v: [e.other_vert(v) for e in v.link_edges if len(e.link_faces) == 1] for v in boundary}
    for it in range(40):
        f = 0.5 if it % 2 == 0 else -0.53
        new = {}
        for v, ns in bnb.items():
            if len(ns) == 2:
                avg = (ns[0].co + ns[1].co) * 0.5
                new[v] = v.co + (avg - v.co) * f
        for v, c in new.items():
            v.co = c
    if smooth > 0:
        inner = [v for v in bm.verts if v not in boundary]
        for _ in range(smooth):
            bmesh.ops.smooth_vert(bm, verts=inner, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    if sole:
        zmin = min(v.co.z for v in bm.verts)
        for v in bm.verts:
            if v.co.z < zmin + 0.035:
                v.co.z = max(0.0, zmin)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    if sole:
        sm = bpy.data.materials.get("Shoe_Sole") or bpy.data.materials.new("Shoe_Sole")
        ob.data.materials.append(sm)
        for p in ob.data.polygons:
            if max(ob.data.vertices[i].co.z for i in p.vertices) < 0.045:
                p.material_index = 1
    if solid > 0.0:
        m = ob.modifiers.new("solid", "SOLIDIFY")
        m.thickness = solid
        m.offset = -1.0
        m.use_rim = True
        # o modificador de armadura precisa vir por último
        arm_mod = [mm for mm in ob.modifiers if mm.type == "ARMATURE"]
        for am in arm_mod:
            bpy.context.view_layer.objects.active = ob
            bpy.ops.object.modifier_move_to_index(modifier=am.name, index=len(ob.modifiers) - 1)
    return ob


def stripe_colors(ob, fn):
    """Grava em COLOR_0 uma máscara (vermelho = faixa do time) calculada na pose de repouso."""
    me = ob.data
    if "Col" in me.color_attributes:
        me.color_attributes.remove(me.color_attributes["Col"])
    # FLOAT_COLOR guarda o valor linear como está (BYTE_COLOR passaria por sRGB e deslocaria a borda)
    me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    col = me.color_attributes["Col"]
    me.color_attributes.active_color = col
    me.color_attributes.render_color_index = me.color_attributes.find("Col")
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            r = fn(me.vertices[vi].co)
            col.data[li].color = (float(r), 0.0, 0.0, 1.0)


def scale_head(objs, arm):
    """Cabeça um pouco maior (estilo), proporcional ao peso do osso Head."""
    hb = arm.data.bones["Head"]
    pivot = arm.matrix_world @ hb.head_local
    for ob in objs:
        g = ob.vertex_groups.get("Head")
        if g is None:
            continue
        for v in ob.data.vertices:
            w = 0.0
            for gg in v.groups:
                if gg.group == g.index:
                    w = gg.weight
            if w > 0.0:
                k = 1.0 + (HEAD_SCALE - 1.0) * w
                v.co = pivot + (v.co - pivot) * k


def tank(arm, body):
    """Tanque de tinta nas costas, preso ao osso spine_03."""
    sp = arm.data.bones["spine_03"]
    c = arm.matrix_world @ sp.head_local
    # costas: lado oposto ao rosto
    back_y = max(v.co.y for v in body.data.vertices if abs(v.co.z - (c.z - 0.06)) < 0.05 and abs(v.co.x) < 0.08)
    r, h = 0.082, 0.30
    cy = back_y + r + 0.035
    cz = c.z - 0.10
    objs = []
    def cyl(name, rad, depth, z, mat, verts=28):
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=rad, depth=depth, location=(0, cy, z))
        o = bpy.context.active_object
        o.name = name
        o.data.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        objs.append(o)
        return o
    cyl("Tank_Glass", r, h * 0.62, cz, "Tank_Glass")
    ink = cyl("Tank_Ink", r * 0.86, h * 0.6, cz, "Tank_Ink")
    # UV.y = altura relativa (0 embaixo, 1 em cima) para o shader do nível de tinta
    me = ink.data
    uv = me.uv_layers.active or me.uv_layers.new()
    z0, z1 = cz - h * 0.3, cz + h * 0.3
    for poly in me.polygons:
        for li in poly.loop_indices:
            vz = me.vertices[me.loops[li].vertex_index].co.z + ink.location.z
            uv.data[li].uv = (0.5, (vz - z0) / (z1 - z0))
    cyl("Tank_CapTop", r * 1.08, h * 0.16, cz + h * 0.38, "Tank_Metal")
    cyl("Tank_CapBot", r * 1.08, h * 0.16, cz - h * 0.38, "Tank_Metal")
    cyl("Tank_Nozzle", r * 0.32, h * 0.12, cz + h * 0.5, "Tank_Metal", 16)
    for o in objs:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.shade_smooth()
        vg = o.vertex_groups.new(name="spine_03")
        vg.add([v.index for v in o.data.vertices], 1.0, "REPLACE")
        o.parent = arm
        md = o.modifiers.new("arm", "ARMATURE")
        md.object = arm
    # junta as partes de metal num objeto só
    metal = [o for o in objs if o.name.startswith(("Tank_Cap", "Tank_Nozzle"))]
    bpy.ops.object.select_all(action="DESELECT")
    for o in metal:
        o.select_set(True)
    bpy.context.view_layer.objects.active = metal[0]
    bpy.ops.object.join()
    bpy.context.active_object.name = "Tank_Metal"


def build(kind):
    reset()
    fname = "Superhero_%s_FullBody.gltf" % ("Female" if kind == "f" else "Male")
    new = imp(BASE + fname)
    kill([o for o in new if o.name.startswith("Icosphere")])
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    arm.name = "Armature"
    body = [o for o in bpy.data.objects if o.type == "MESH" and o.name.lower().startswith("superhero")][0]
    body.name = "Body"
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith("Eyebrows"):
            o.name = "Brows_Base"
    # cabelos: reaproveita a mesma armadura
    for hn in HAIRS:
        objs = imp(HAIR + hn + ".gltf")
        for o in objs:
            if o.type == "MESH" and o.name.startswith(hn):
                o.parent = arm
                for m in o.modifiers:
                    if m.type == "ARMATURE":
                        m.object = arm
                o.name = hn
        kill([o for o in objs if o.type == "ARMATURE" or o.name.startswith("Icosphere")])

    bones = arm.data.bones
    zp = (arm.matrix_world @ bones["pelvis"].head_local).z
    zneck = (arm.matrix_world @ bones["neck_01"].head_local).z
    yneck = (arm.matrix_world @ bones["neck_01"].head_local).y

    def neck_hole(co, rad, drop):
        # gola redonda em volta do pescoço; os ombros continuam cobertos até em cima
        rr = (co.x * co.x + (co.y - yneck) * (co.y - yneck)) ** 0.5
        return co.z > zneck + 0.035 or (rr < rad and co.z > zneck - drop)
    zknee = (arm.matrix_world @ bones["calf_l"].head_local).z
    zwaist = zp + 0.07
    up_l = arm.matrix_world @ bones["upperarm_l"].head_local
    lo_l = arm.matrix_world @ bones["lowerarm_l"].head_local
    hand_l = arm.matrix_world @ bones["hand_l"].head_local

    def arm_t(co):
        # 0 no ombro, 1 no cotovelo, 2 no pulso (lado pelo sinal de x)
        sx = 1.0 if co.x >= 0 else -1.0
        a = Vector((abs(co.x), co.y, co.z))
        u = Vector((abs(up_l.x), up_l.y, up_l.z))
        l = Vector((abs(lo_l.x), lo_l.y, lo_l.z))
        h = Vector((abs(hand_l.x), hand_l.y, hand_l.z))
        d1 = (l - u).length
        t = (a - u).dot((l - u).normalized()) / d1
        if t > 1.0:
            t = 1.0 + (a - l).dot((h - l).normalized()) / (h - l).length
        return t

    torso = {"spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"}
    uarm = {"upperarm_l", "upperarm_r"}
    larm = {"lowerarm_l", "lowerarm_r"}

    def tee(i, co, d):
        if neck_hole(co, 0.078, 0.055):
            return False
        if d in torso:
            return True
        if d in uarm:
            return arm_t(co) < 0.62
        if d == "pelvis":
            return co.z > zwaist - 0.045
        return False

    def hoodie(i, co, d):
        if neck_hole(co, 0.07, 0.01):
            return False
        if d in torso or d in uarm:
            return True
        if d in larm:
            return arm_t(co) < 1.86
        if d == "pelvis":
            return co.z > zwaist - 0.05
        return False

    def pants(i, co, d):
        if d in {"thigh_l", "thigh_r", "calf_l", "calf_r"}:
            return co.z > 0.11
        if d == "pelvis":
            return co.z < zwaist + 0.015
        return False

    def shorts(i, co, d):
        if d in {"thigh_l", "thigh_r"}:
            return co.z > zknee + 0.07
        if d == "pelvis":
            return co.z < zwaist + 0.015
        return False

    def shoes(i, co, d):
        if d in {"foot_l", "foot_r", "ball_l", "ball_r", "ball_leaf_l", "ball_leaf_r"}:
            return True
        if d in {"calf_l", "calf_r"}:
            return co.z < 0.15
        return False

    def mat(n):
        return bpy.data.materials.get(n) or bpy.data.materials.new(n)

    top_a = garment(body, "Top_Tee", tee, 0.022, mat("Cloth_Top"), hem=0.01, smooth=6)
    top_b = garment(body, "Top_Hoodie", hoodie, 0.036, mat("Cloth_Top"), hem=0.008, solid=0.006, smooth=10)
    bot_a = garment(body, "Bottom_Pants", pants, 0.02, mat("Cloth_Bottom"), hem=0.012, smooth=4)
    bot_b = garment(body, "Bottom_Shorts", shorts, 0.022, mat("Cloth_Bottom"), hem=0.014, smooth=4)
    shoe = garment(body, "Shoes", shoes, 0.022, mat("Cloth_Shoes"), hem=0.0, solid=0.0, sole=True)
    # máscaras da faixa do time (vermelho em COLOR_0)
    zchest = (arm.matrix_world @ bones["spine_03"].head_local).z
    # máscaras contínuas: 0.5 fica exatamente na borda da faixa; o shader corta em 0.5,
    # então a borda sai reta mesmo em malha de baixa resolução (sem degraus de triângulo)
    def band(d, half, ramp=0.05):
        return max(0.0, min(1.0, 0.5 + (half - d) / ramp))

    chest = lambda co: band(abs(co.z - (zchest - 0.02)), 0.028)
    stripe_colors(top_a, chest)
    stripe_colors(top_b, lambda co: max(chest(co), min(band(-(abs(co.x) - 0.25), 0.0, 0.08), band(-(arm_t(co) - 1.72), 0.0, 0.25))))
    stripe_colors(bot_a, lambda co: min(band(abs(abs(co.x) - 0.155), 0.018, 0.04), band(-(co.z - (zknee - 0.1)), 0.0, 0.08)))
    stripe_colors(bot_b, lambda co: band(abs(abs(co.x) - 0.155), 0.018, 0.04))
    stripe_colors(shoe, lambda co: 1.0 if co.z < 0.03 else 0.0)
    # marcas no rosto: máscara verde no próprio corpo (pinta de time nas bochechas)
    eyes = bpy.data.objects.get("Eyes")
    ec = sum((v.co for v in eyes.data.vertices), Vector()) / len(eyes.data.vertices)
    me = body.data
    if "Col" not in me.color_attributes:
        me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    col = me.color_attributes["Col"]
    me.color_attributes.active_color = col
    me.color_attributes.render_color_index = me.color_attributes.find("Col")
    hb = arm.matrix_world @ bones["Head"].head_local
    front = -1.0 if ec.y < hb.y else 1.0
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            g = 0.0
            dx = abs(co.x) - 0.05
            dz = co.z - (ec.z - 0.034)
            if (co.y - ec.y) * front > -0.03 and abs(dx) < 0.013:
                if abs(dz) < 0.0032 or abs(dz + 0.011) < 0.0032:
                    g = 1.0
            col.data[li].color = (0.0, g, 0.0, 1.0)

    scale_head([o for o in bpy.data.objects if o.type == "MESH"], arm)
    tank(arm, body)

    # animações: aplica as ações da biblioteca na mesma armadura
    ual = imp(UAL)
    ual_arm = [o for o in ual if o.type == "ARMATURE"][0]
    if arm.animation_data is None:
        arm.animation_data_create()
    for an in ANIMS:
        act = bpy.data.actions.get(an)
        if act is None:
            print("FALTA", an)
            continue
        act.use_fake_user = True
        tr = arm.animation_data.nla_tracks.new()
        tr.name = an
        arm.animation_data.action = act
        if hasattr(arm.animation_data, "action_slot") and len(act.slots) > 0:
            arm.animation_data.action_slot = act.slots[0]
        st = tr.strips.new(an, int(act.frame_range[0]), act)
        st.name = an
        arm.animation_data.action = None
    kill(ual)

    bpy.ops.object.select_all(action="DESELECT")
    path = "%s/matiz_%s.glb" % (OUT, kind)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_image_format="NONE",
        export_apply=True, export_animations=True, export_animation_mode="NLA_TRACKS",
        export_skins=True, export_attributes=True, export_vertex_color="ACTIVE",
        export_all_vertex_colors=True, export_force_sampling=True, export_optimize_animation_size=True,
    )
    print("OK", path, [o.name for o in bpy.data.objects if o.type == "MESH"])


for k in ["f", "m"]:
    build(k)
