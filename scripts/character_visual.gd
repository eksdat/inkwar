class_name CharacterVisual
extends Node3D
## Personagem 3D do InkWar.
## Modelo: Universal Base Characters (Quaternius, CC0) com roupas, tanque e marcas geradas no Blender
## (ver tools/blender/build_matiz.py). Animações: Universal Animation Library (Quaternius, CC0).
## Armas: Blaster Kit (Kenney, CC0) recoloridas pelo time, mais rolo, trincha e balde feitos no Blender.
## A parte de cima do corpo mira (poses Pistol_Aim) e a de baixo corre na direção do movimento.

const MODEL_SCALE := 0.7
## os modelos da Kenney têm cerca de 1 m; este fator os deixa do tamanho de um brinquedo na mão
const KENNEY_SCALE := 0.48
const UPPER := ["spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r",
	"lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]
const HAIR_MESH := {"repartido": "Hair_SimpleParted", "longo": "Hair_Long", "coques": "Hair_Buns", "raspado": "Hair_Buzzed"}
## arma -> modelo e ajuste na mão (escala, deslocamento em metros no espaço da arma)
const WEAPON_MODEL := {
	"spray": ["blaster-j", 0.95], "mangueira": ["blaster-g", 1.0], "aerografo": ["blaster-e", 1.05],
	"leque": ["blaster-q", 0.95], "baloes": ["blaster-b", 0.9], "gotejador": ["blaster-p", 0.95],
	"pistola": ["blaster-a", 1.0], "rolo": ["Rolo", 1.0], "pincel": ["Trincha", 1.0], "balde": ["Balde", 1.0],
}

static var _mesh_cache := {}
static var _scene_cache := {}
static var _tex_cache := {}
static var _shader_cache := {}
static var _grip_cache := {}

var model: Node3D
var body: Node3D            # compatibilidade: o retrato do menu sobe e desce este nó
var ink_pivot: Node3D       # compatibilidade: escala em y = nível de tinta (o tanque lê daqui)
var skel: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var weapon: Node3D
var roller: Node3D
var bubble: MeshInstance3D
var twist: TwistMod
var team_color := Color.WHITE
var _ink_mat: ShaderMaterial
var _weapon_mats: Array[ShaderMaterial] = []
var _flash_mats: Array[ShaderMaterial] = []
var _air := 0.0
var _slide := 0.0
var _lower_off := 0.0
var _last_recoil := 0.0
var _pitch := 0.0
var _vel := Vector3.ZERO
var _sliding := false
var _grounded := true
var _ink_level := 1.0


## Gira a coluna para o tronco continuar mirando enquanto as pernas viram para o movimento.
class TwistMod extends SkeletonModifier3D:
	var yaw := 0.0
	var pitch := 0.0
	var _bone := -1

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		if _bone < 0:
			_bone = sk.find_bone("spine_01")
			if _bone < 0:
				return
		if absf(yaw) < 0.001 and absf(pitch) < 0.001:
			return
		var parent := sk.get_bone_parent(_bone)
		var gp := sk.get_bone_global_pose(_bone)
		var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
		var rb := Basis(up, yaw)
		var nb := rb * gp.basis
		var pgp := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
		var local := pgp.basis.inverse() * nb
		sk.set_bone_pose_rotation(_bone, local.get_rotation_quaternion())


# ---------------- utilidades (também usadas por outros scripts) ----------------

static func _cm(key: String, make: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make.call()
	return _mesh_cache[key]


static func mat(c: Color, rough := 0.8, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m


static func cyl(t: float, b: float, h: float, seg := 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = t
	c.bottom_radius = b
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func sph(r: float, hemi := false, seg := 18) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r if hemi else r * 2.0
	s.is_hemisphere = hemi
	s.radial_segments = seg
	s.rings = maxi(6, seg / 2)
	return s


static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	return t


static func _tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		_tex_cache[name] = load("res://assets/characters/tex/%s.png" % name)
	return _tex_cache[name]


static func _shader(name: String) -> Shader:
	if not _shader_cache.has(name):
		_shader_cache[name] = load("res://shaders/%s.gdshader" % name)
	return _shader_cache[name]


static func _scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	return _scene_cache[path]


func _add(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _smat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(shader)
	return m


# ---------------- montagem ----------------

func build(app: Dictionary, team: int, fin: Color, wi: int, _show_ring := true) -> void:
	for c in get_children():
		c.queue_free()
	_flash_mats.clear()
	_weapon_mats.clear()
	team_color = GameData.TEAMS[team].color
	var f: bool = app.get("body", "f") == "f"
	var skin: Color = GameData.SKINS[clampi(int(app.get("skin", 2)), 0, GameData.SKINS.size() - 1)]
	var hairc: Color = GameData.HAIRC[clampi(int(app.get("hairc", 0)), 0, GameData.HAIRC.size() - 1)]
	var outc: Color = GameData.OUTC[clampi(int(app.get("outc", 0)), 0, GameData.OUTC.size() - 1)]
	var outfit: String = app.get("outfit", "camiseta")
	var hair: String = app.get("hair", "longo")
	var acc: String = app.get("acc", "nada")

	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	model = _scene("res://assets/characters/matiz_%s.glb" % ("f" if f else "m")).instantiate()
	model.scale = Vector3.ONE * MODEL_SCALE
	body.add_child(model)
	skel = model.find_child("Skeleton3D", true, false)
	player = model.find_child("AnimationPlayer", true, false)
	ink_pivot = Node3D.new()
	add_child(ink_pivot)

	# materiais
	var bodyk := "f" if f else "m"
	var hair_name: String = HAIR_MESH.get(hair, "Hair_Long")
	if hair == "raspado" and f:
		hair_name = "Hair_BuzzedFemale"
	var top := "Top_Hoodie" if outfit == "moletom" else "Top_Tee"
	var bottom := "Bottom_Shorts" if outfit == "bermuda" else "Bottom_Pants"
	var bottom_c := _bottom_color(outc)
	for c in skel.get_children():
		if not c is MeshInstance3D:
			continue
		var mi: MeshInstance3D = c
		var n := String(mi.name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if n == "Body":
			var m := _smat("char_skin")
			m.set_shader_parameter("albedo_tex", _tex("body_%s_albedo" % bodyk))
			m.set_shader_parameter("normal_tex", _tex("body_%s_normal" % bodyk))
			m.set_shader_parameter("rough_tex", _tex("body_%s_rough" % bodyk))
			m.set_shader_parameter("skin", skin)
			m.set_shader_parameter("team", team_color)
			mi.material_override = m
			_flash_mats.append(m)
		elif n == "Eyes":
			var em := StandardMaterial3D.new()
			em.albedo_texture = _tex("eye_albedo")
			em.roughness = 0.15
			mi.material_override = em
		elif n == "Brows_Base" or n.begins_with("Hair_"):
			var want := n == "Brows_Base" or n == hair_name or (n == "Hair_Beard" and acc == "barba")
			mi.visible = want
			if want:
				var hm := _smat("hair")
				var src: Material = mi.mesh.surface_get_material(0)
				var two := src != null and String(src.resource_name).contains("Hair_2")
				hm.set_shader_parameter("albedo_tex", _tex("hair2_albedo" if two else "hair1_albedo"))
				hm.set_shader_parameter("normal_tex", _tex("hair2_normal" if two else "hair1_normal"))
				hm.set_shader_parameter("color", hairc.darkened(0.25) if n == "Brows_Base" else hairc)
				mi.material_override = hm
				_flash_mats.append(hm)
		elif n.begins_with("Top_") or n.begins_with("Bottom_"):
			var want2 := n == top or n == bottom
			mi.visible = want2
			if want2:
				var cm := _smat("cloth")
				cm.set_shader_parameter("base_color", outc if n.begins_with("Top_") else bottom_c)
				cm.set_shader_parameter("team", team_color)
				mi.material_override = cm
				_flash_mats.append(cm)
		elif n == "Shoes":
			var up := _smat("cloth")
			up.set_shader_parameter("base_color", Color("eeeae2"))
			up.set_shader_parameter("team", team_color)
			up.set_shader_parameter("weave", 0.4)
			mi.set_surface_override_material(0, up)
			var so := mat(team_color, 0.55)
			mi.set_surface_override_material(1, so)
			_flash_mats.append(up)
		elif n == "Tank_Ink":
			_ink_mat = _smat("tank_ink")
			_ink_mat.set_shader_parameter("team", team_color)
			mi.material_override = _ink_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == "Tank_Glass":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.85, 0.92, 0.95, 0.22)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.roughness = 0.05
			g.metallic_specular = 0.9
			mi.material_override = g
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n == "Tank_Metal":
			mi.material_override = mat(Color("3b3d44"), 0.42, 0.55)

	if acc in ["oculos", "bone", "fones"]:
		_build_acc(acc, outc)
	weapon = _build_weapon(GameData.WEAPONS[clampi(wi, 0, GameData.WEAPONS.size() - 1)].id, fin)
	_setup_tree()

	bubble = MeshInstance3D.new()
	bubble.mesh = sph(0.95, false, 24)
	bubble.position.y = 0.68
	var bm := mat(Color(team_color, 0.16), 0.1, 0.0, 0.4)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bubble.material_override = bm
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.visible = false
	add_child(bubble)


func _bottom_color(top: Color) -> Color:
	# calça/bermuda em tons neutros que combinam com a parte de cima
	var opts := [Color("2b2f3a"), Color("3d4a5c"), Color("5a4c3c"), Color("1f2024"), Color("6b6f78")]
	return opts[int(top.h * 997.0 + top.v * 31.0) % opts.size()]


func _bone_attach(bone: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	return ba


## Posição e direção desejadas da arma na pose de mira, convertidas para o espaço do osso da mão.
func _grip_offset() -> Transform3D:
	var key := String(model.scene_file_path)
	if _grip_cache.has(key):
		return _grip_cache[key]
	var anim := player.get_animation("Pistol_Aim_Neutral")
	var hb := skel.find_bone("hand_r")
	# pose da mão no primeiro quadro da animação de mira (espaço do esqueleto)
	var poses := {}
	for i in anim.get_track_count():
		var p := String(anim.track_get_path(i))
		var bn := p.get_slice(":", 1)
		if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			poses[bn] = anim.rotation_track_interpolate(i, 0.05)
	var gt := Transform3D()
	var chain := []
	var b := hb
	while b >= 0:
		chain.push_front(b)
		b = skel.get_bone_parent(b)
	for bi in chain:
		var rest := skel.get_bone_rest(bi)
		var bn2 := skel.get_bone_name(bi)
		var rot: Quaternion = poses.get(bn2, rest.basis.get_rotation_quaternion())
		gt = gt * Transform3D(Basis(rot), rest.origin)
	# arma: cano para a frente do personagem (+Z), em cima para +Y, um pouco à frente da palma
	var want := Basis.IDENTITY
	var off := gt.basis.inverse() * want
	var o := Transform3D(off.orthonormalized(), gt.basis.inverse() * Vector3(0.0, 0.035, 0.05))
	_grip_cache[key] = o
	return o


func _build_weapon(id: String, fin: Color) -> Node3D:
	var info: Array = WEAPON_MODEL.get(id, ["blaster-j", 1.0])
	var holder := _bone_attach("hand_r")
	var g := Node3D.new()
	holder.add_child(g)
	g.transform = _grip_offset()
	var inner: Node3D
	if String(info[0]).begins_with("blaster"):
		inner = _scene("res://assets/weapons/%s.glb" % info[0]).instantiate()
		var wm := _smat("team_recolor")
		wm.set_shader_parameter("colormap", load("res://assets/weapons/Textures/colormap.png"))
		wm.set_shader_parameter("team", team_color)
		wm.set_shader_parameter("body", fin.darkened(0.35))
		_weapon_mats.append(wm)
		_apply_all(inner, wm)
		# os blasters da Kenney apontam para +Z; a mão fica logo acima do carregador
		var k := float(info[1]) * KENNEY_SCALE / MODEL_SCALE
		var grip := Vector3(0, -0.06, -0.12)
		var mag := inner.find_child("magazine", true, false)
		if mag is Node3D:
			grip = (mag as Node3D).position + Vector3(0, 0.07, -0.02)
		inner.position = -grip * k
		inner.scale = Vector3.ONE * k
		g.add_child(inner)
		for mi3 in inner.find_children("*", "MeshInstance3D", true, false):
			(mi3 as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return g
	else:
		var tools: Node3D = _scene("res://assets/weapons/tools.glb").instantiate()
		inner = Node3D.new()
		for c in tools.get_children():
			if String(c.name) == String(info[0]):
				tools.remove_child(c)
				c.owner = null
				inner.add_child(c)
		tools.free()
		for mi in inner.find_children("*", "MeshInstance3D", true, false):
			var m3: MeshInstance3D = mi
			for s in m3.mesh.get_surface_count():
				var src: Material = m3.mesh.surface_get_material(s)
				var nm := String(src.resource_name) if src else ""
				var mm: Material
				if nm.begins_with("Tool_Ink"):
					mm = mat(team_color, 0.3, 0.0, 0.25)
				elif nm.begins_with("Tool_Metal"):
					mm = mat(fin.lerp(Color("9aa0a8"), 0.5), 0.35, 0.6)
				elif nm.begins_with("Tool_Wood"):
					mm = mat(Color("a8744a"), 0.7)
				else:
					mm = mat(Color("2a2b31"), 0.6)
				m3.set_surface_override_material(s, mm)
		if String(info[0]) == "Rolo":
			roller = inner
	inner.scale = Vector3.ONE * float(info[1]) / MODEL_SCALE
	g.add_child(inner)
	for mi2 in inner.find_children("*", "MeshInstance3D", true, false):
		(mi2 as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return g


func _apply_all(n: Node, m: Material) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m


func _build_acc(a: String, oc: Color) -> void:
	var ha := _bone_attach("Head")
	var g := Node3D.new()
	ha.add_child(g)
	# espaço do osso Head: +Y sobe ao longo do pescoço/cabeça; centro da cabeça ~0,11 m acima do osso
	var hb := skel.find_bone("Head")
	var rest := skel.get_bone_global_rest(hb)
	g.transform = Transform3D(rest.basis.inverse(), Vector3.ZERO)
	var c := Vector3(0, 0.115, 0.012)
	var dark := mat(Color("26272d"), 0.5, 0.2)
	match a:
		"bone":
			var m := mat(oc, 0.75)
			var cap := _add(g, sph(0.118, true, 28), m, c + Vector3(0, 0.035, -0.005))
			cap.scale = Vector3(1.0, 0.85, 1.07)
			var brim := _add(g, cyl(0.1, 0.1, 0.012, 24), mat(team_color, 0.6), c + Vector3(0, 0.03, 0.12))
			brim.scale = Vector3(1.0, 1.0, 0.75)
		"fones":
			var band := _add(g, torus(0.104, 0.116), dark, c + Vector3(0, 0.0, 0.0))
			band.rotation.x = PI / 2.0
			band.scale = Vector3(1.0, 1.15, 1.0)
			for s in [-1.0, 1.0]:
				var cup := _add(g, cyl(0.042, 0.042, 0.03, 20), mat(team_color, 0.4), c + Vector3(s * 0.106, -0.025, 0.0))
				cup.rotation.z = PI / 2.0
		"oculos":
			for s in [-1.0, 1.0]:
				var lens := _add(g, torus(0.024, 0.032), dark, c + Vector3(s * 0.04, -0.01, 0.112))
				lens.rotation.x = PI / 2.0
				var glass := mat(Color(team_color, 0.35), 0.05)
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				var gl := _add(g, cyl(0.025, 0.025, 0.003, 18), glass, c + Vector3(s * 0.04, -0.01, 0.112))
				gl.rotation.x = PI / 2.0
			_add(g, box(0.03, 0.006, 0.006), dark, c + Vector3(0, -0.005, 0.114))


# ---------------- animação ----------------

func _anim(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = name
	return a


func _setup_tree() -> void:
	tree = AnimationTree.new()
	tree.name = "Tree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = tree.get_path_to(model)
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 8.0
	loco.add_blend_point(_anim("Pistol_Idle"), 0.0, -1, &"Pistol_Idle")
	loco.add_blend_point(_anim("Walk"), 1.2, -1, &"Walk")
	loco.add_blend_point(_anim("Jog_Fwd"), 2.8, -1, &"Jog_Fwd")
	loco.add_blend_point(_anim("Sprint"), 4.6, -1, &"Sprint")
	bt.add_node("loco", loco, Vector2(0, 0))
	var ts := AnimationNodeTimeScale.new()
	bt.add_node("loco_ts", ts, Vector2(200, 0))
	bt.connect_node("loco_ts", 0, "loco")
	var air := AnimationNodeBlend2.new()
	bt.add_node("air", air, Vector2(400, 0))
	bt.add_node("jump", _anim("Jump"), Vector2(200, 150))
	bt.connect_node("air", 0, "loco_ts")
	bt.connect_node("air", 1, "jump")
	var crouch := AnimationNodeBlendSpace1D.new()
	crouch.max_space = 8.0
	crouch.add_blend_point(_anim("Crouch_Idle"), 0.0, -1, &"Crouch_Idle")
	crouch.add_blend_point(_anim("Crouch_Fwd"), 3.0, -1, &"Crouch_Fwd")
	bt.add_node("crouch", crouch, Vector2(400, 150))
	var slide := AnimationNodeBlend2.new()
	bt.add_node("slide", slide, Vector2(600, 0))
	bt.connect_node("slide", 0, "air")
	bt.connect_node("slide", 1, "crouch")
	var aim := AnimationNodeBlendSpace1D.new()
	aim.add_blend_point(_anim("Pistol_Aim_Down"), -1.0, -1, &"Pistol_Aim_Down")
	aim.add_blend_point(_anim("Pistol_Aim_Neutral"), 0.0, -1, &"Pistol_Aim_Neutral")
	aim.add_blend_point(_anim("Pistol_Aim_Up"), 1.0, -1, &"Pistol_Aim_Up")
	aim.min_space = -1.0
	aim.max_space = 1.0
	bt.add_node("aim", aim, Vector2(600, 150))
	var upper := AnimationNodeBlend2.new()
	upper.filter_enabled = true
	bt.add_node("upper", upper, Vector2(800, 0))
	bt.connect_node("upper", 0, "slide")
	bt.connect_node("upper", 1, "aim")
	var shoot := AnimationNodeOneShot.new()
	shoot.filter_enabled = true
	shoot.fadein_time = 0.03
	shoot.fadeout_time = 0.12
	bt.add_node("shoot", shoot, Vector2(1000, 0))
	bt.add_node("shot", _anim("Pistol_Shoot"), Vector2(800, 150))
	bt.connect_node("shoot", 0, "upper")
	bt.connect_node("shoot", 1, "shot")
	bt.connect_node("output", 0, "shoot")
	var sk_path := String(model.get_path_to(skel))
	for bn in UPPER:
		upper.set_filter_path(NodePath("%s:%s" % [sk_path, bn]), true)
		shoot.set_filter_path(NodePath("%s:%s" % [sk_path, bn]), true)
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		if n.contains("index") or n.contains("middle") or n.contains("ring") or n.contains("pinky") or n.contains("thumb"):
			upper.set_filter_path(NodePath("%s:%s" % [sk_path, n]), true)
	tree.tree_root = bt
	tree.active = true
	tree.set("parameters/upper/blend_amount", 1.0)
	twist = TwistMod.new()
	skel.add_child(twist)


func set_motion(vel: Vector3, grounded: bool, sliding: bool, pitch: float) -> void:
	_vel = vel
	_grounded = grounded
	_sliding = sliding
	_pitch = pitch


func fire_anim() -> void:
	if tree:
		tree.set("parameters/shoot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Chamado todo quadro pelo jogador (ou pelo retrato do menu).
func animate(delta: float, speed: float, recoil: float, ink_frac: float, rolling: bool, charge: float, shield: bool, flash: float) -> void:
	if tree == null:
		return
	var hv := Vector2(_vel.x, _vel.z)
	var hs := hv.length()
	if hs < 0.05:
		hs = speed
	# direção das pernas em relação à mira (o nó inteiro já está virado para a mira)
	var want_off := 0.0
	var backwards := false
	if hs > 0.6 and hv.length() > 0.05:
		var move_yaw := atan2(hv.x, hv.y)
		var diff := wrapf(move_yaw - global_rotation.y, -PI, PI)
		if absf(diff) > PI * 0.62:
			backwards = true
			diff = wrapf(diff - PI, -PI, PI)
		want_off = clampf(diff, -1.25, 1.25)
	_lower_off = lerp_angle(_lower_off, want_off, 1.0 - exp(-delta * 10.0))
	model.rotation.y = _lower_off
	twist.yaw = -_lower_off
	_air = move_toward(_air, 0.0 if _grounded else 1.0, delta * 6.0)
	_slide = move_toward(_slide, 1.0 if _sliding else 0.0, delta * 9.0)
	tree.set("parameters/loco/blend_position", hs / MODEL_SCALE * 0.7)
	tree.set("parameters/loco_ts/scale", (-1.0 if backwards else 1.0) * maxf(1.0, hs / 4.2))
	tree.set("parameters/air/blend_amount", _air)
	tree.set("parameters/slide/blend_amount", _slide)
	tree.set("parameters/crouch/blend_position", hs)
	tree.set("parameters/aim/blend_position", clampf(_pitch / 0.6, -1.0, 1.0))
	tree.set("parameters/upper/blend_amount", 1.0 - _slide)
	if recoil > _last_recoil + 0.3:
		fire_anim()
	_last_recoil = recoil
	# tanque: nível de tinta (o retrato do menu ainda usa ink_pivot.scale.y)
	var lvl := ink_frac
	_ink_level = lerpf(_ink_level, lvl, 1.0 - exp(-delta * 12.0))
	if _ink_mat:
		_ink_mat.set_shader_parameter("level", clampf(_ink_level, 0.0, 1.0))
		_ink_mat.set_shader_parameter("wobble", clampf(hs / 5.0, 0.0, 1.0))
	if roller:
		roller.rotation.x += (hs if rolling else hs * 0.3) * delta / 0.075
	for wm in _weapon_mats:
		wm.set_shader_parameter("glow", charge * 2.0)
	for m in _flash_mats:
		m.set_shader_parameter("flash", flash)
	if bubble:
		bubble.visible = shield
