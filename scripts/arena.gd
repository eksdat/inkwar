class_name Arena
extends Node3D
## Monta a arena a partir da definição do mapa: céu, mar, chão com tinta,
## muretas, obstáculos com colisão e as três bases com barreira.

var geo: ArenaGeo
var ground_mat: ShaderMaterial
var sun: DirectionalLight3D
var env: Environment
var _spinners: Array[MeshInstance3D] = []


var paint_ref: PaintLayer
var wall_mats: Array[ShaderMaterial] = []
var top_mats: Array[ShaderMaterial] = []


var map_style := ""


func build(map_def: Dictionary, paint: PaintLayer, quality: int, pattern_on: bool) -> void:
	map_style = String(map_def.style)
	geo = ArenaGeo.new(map_def)
	paint_ref = paint
	paint.setup(geo)
	var sty: Dictionary = GameData.STYLES[map_def.style]
	_environment(quality)
	_sea()
	_skyline()
	_ground(sty, paint, pattern_on)
	_walls(sty)
	if geo.shape == "level":
		LevelBuilder.build(self, geo, paint, sty, pattern_on)
		_level_dressing()
	for o in geo.obs:
		_obstacle(o, map_def.style)
	for p in geo.pads:
		_pad(p)


## Ambiente de luz de Porto Matiz: manhã clara, sol quente e baixo, sombra fria e névoa de maresia.
## Compartilhado pelo jogo, pelo menu e pelo laboratório ArtDirection_Review.
static func make_environment(quality: int) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color("5b8fbf")
	psm.sky_horizon_color = Color("e6dccb")
	psm.ground_horizon_color = Color("e6dccb")
	psm.ground_bottom_color = Color("41575f")
	psm.sun_angle_max = 12.0
	psm.sun_curve = 0.12
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.38
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	e.fog_enabled = true
	e.fog_light_color = Color("e2d8c6")
	e.fog_density = 0.0055
	e.fog_aerial_perspective = 0.55
	e.fog_sky_affect = 0.25
	if quality >= 1:
		e.ssao_enabled = true
		e.ssao_radius = 1.1
		e.ssao_intensity = 2.2
		e.ssao_power = 1.6
		e.ssao_detail = 0.6
	if quality >= 2:
		e.glow_enabled = true
		e.glow_intensity = 0.1
		e.glow_bloom = 0.0
		e.glow_hdr_threshold = 2.0
	return e


## Enfeites do cais (pacote livre da Kenney): um barco atracado em cada divisa entre dois times,
## botes perto das bases e bandeiras do time no fundo de cada base. Tudo fica fora do caminho
## dos jogadores e não tem colisão.
func _level_dressing() -> void:
	var ships: Array[PackedScene] = [load("res://assets/props/pirate/ship-large.glb"), load("res://assets/props/pirate/ship-medium.glb")]
	var row: PackedScene = load("res://assets/props/pirate/boat-row-small.glb")
	var flag: PackedScene = load("res://assets/props/pirate/flag-high.glb")
	var palms: Array[PackedScene] = [load("res://assets/props/pirate/palm-straight.glb"), load("res://assets/props/pirate/palm-bend.glb")]
	var cmap: Texture2D = load("res://assets/props/pirate/Textures/colormap.png")
	var lvl = geo.level_script
	var base_u: float = lvl.SPAWN_U
	var base_h: float = lvl.SPAWN_H
	var edge: float = float(lvl.OUTLINE[lvl.OUTLINE.size() - 1][1])
	for k in 3:
		var a: float = GameData.base_ang(k)
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x)
		var b := a + PI / 3.0
		var bd := Vector2(cos(b), sin(b))
		if map_style == "porto":
			# barco na divisa entre dois times e botes atrás da base
			var ship: Node3D = ships[k % 2].instantiate()
			ship.position = Vector3(bd.x, 0, bd.y) * (edge + 4.5) + Vector3(0, -2.2, 0)
			ship.rotation.y = -b
			add_child(ship)
			for sgn in [-1.0, 1.0]:
				var q: Vector2 = dir * (base_u + 8.5) + side * 9.0 * sgn
				var boat: Node3D = row.instantiate()
				boat.position = Vector3(q.x, -1.75, q.y)
				boat.rotation.y = a + 0.5 * sgn
				add_child(boat)
		else:
			# coqueiros do lado de fora da borda, entre as bases
			for off in [-0.42, 0.0, 0.42]:
				var pa: float = b + float(off)
				var r := edge + 2.2
				var palm: Node3D = palms[(k + absi(int(float(off) * 10.0))) % 2].instantiate()
				palm.position = Vector3(cos(pa) * r, -0.2, sin(pa) * r)
				palm.rotation.y = pa * 3.0
				palm.scale = Vector3.ONE * (1.6 if map_style == "jardim" else 1.3)
				add_child(palm)
		# bandeiras do time nos cantos do fundo da base
		for sgn in [-1.0, 1.0]:
			var q2: Vector2 = dir * (base_u + 3.4) + side * 5.6 * sgn
			var f: Node3D = flag.instantiate()
			f.position = Vector3(q2.x, base_h, q2.y)
			f.rotation.y = -a + PI / 2.0
			f.scale = Vector3.ONE * 1.2
			add_child(f)
			var fm := ShaderMaterial.new()
			fm.shader = load("res://shaders/team_recolor.gdshader")
			fm.set_shader_parameter("colormap", cmap)
			fm.set_shader_parameter("team", GameData.TEAMS[k].color)
			fm.set_shader_parameter("body", Color("5a5148"))
			for mi in f.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = fm
	if map_style == "praca":
		# jatos de água no alto da fonte
		var top := Node3D.new()
		top.position = Vector3(0, 3.0 - 1.25, 0)
		add_child(top)
		_fountain_spray(top, 1.0)


func _environment(quality: int) -> void:
	env = make_environment(quality)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -38, 0)
	sun.light_energy = 1.35
	sun.light_color = Color("ffe6c4")
	sun.shadow_enabled = quality >= 1
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 0.7
	sun.shadow_bias = 0.04
	add_child(sun)


func _sea() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	pm.subdivide_width = 90
	pm.subdivide_depth = 90
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	mi.material_override = sm
	mi.position.y = -1.6
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _ground(sty: Dictionary, paint: PaintLayer, pattern_on: bool) -> void:
	var mi := MeshInstance3D.new()
	if geo.shape == "level":
		var poly := geo.outline
		var idx := Geometry2D.triangulate_polygon(poly)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var z2 := Vector2.ZERO
		for i in range(0, idx.size(), 3):
			var q0: Vector2 = poly[idx[i]]
			var q1: Vector2 = poly[idx[i + 1]]
			var q2: Vector2 = poly[idx[i + 2]]
			LevelBuilder._tri(st, Vector3(q0.x, 0, q0.y), Vector3(q1.x, 0, q1.y), Vector3(q2.x, 0, q2.y), Vector3.UP, Color.WHITE, [z2, z2, z2], [z2, z2, z2])
		mi.mesh = st.commit()
	else:
		var pm := PlaneMesh.new()
		pm.size = Vector2(paint.half * 2.0, paint.half * 2.0)
		mi.mesh = pm
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/ground.gdshader")
	ground_mat.set_shader_parameter("paint_tex", paint.tex)
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	nt.noise = fn
	ground_mat.set_shader_parameter("noise_tex", nt)
	ground_mat.set_shader_parameter("half_size", paint.half)
	ground_mat.set_shader_parameter("paint_px", float(PaintLayer.IMG))
	ground_mat.set_shader_parameter("team_a", GameData.TEAMS[0].color)
	ground_mat.set_shader_parameter("accent_a", Color("d8cbb3"))
	ground_mat.set_shader_parameter("accent_b", Color("4f4b47"))
	ground_mat.set_shader_parameter("floor_a", sty.floor_a)
	ground_mat.set_shader_parameter("floor_b", sty.floor_b)
	ground_mat.set_shader_parameter("grout", sty.grout)
	ground_mat.set_shader_parameter("style", sty.style)
	ground_mat.set_shader_parameter("ring_on", geo.shape != "level" or map_style == "praca")
	if geo.shape == "level" and map_style == "praca":
		# calçadão em ondas numa faixa larga em volta da fonte
		ground_mat.set_shader_parameter("ring_r0", 7.6)
		ground_mat.set_shader_parameter("ring_r1", 15.5)
	ground_mat.set_shader_parameter("pattern_on", pattern_on)
	ground_mat.set_shader_parameter("team_b", GameData.TEAMS[1].color)
	ground_mat.set_shader_parameter("team_c", GameData.TEAMS[2].color)
	geo.shader_params(ground_mat)
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# chão físico: uma laje grande; as muretas impedem sair da arena
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(paint.half * 2.0 + 6.0, 1, paint.half * 2.0 + 6.0)
	cs.shape = bs
	cs.position.y = -0.5
	body.add_child(cs)
	add_child(body)


func _walls(sty: Dictionary) -> void:
	var eds := geo.edges()
	var n := eds.size()
	var wall_mm := _multimesh(n, sty.wall, 0.7, true)
	var trim_mm := _multimesh(n, sty.trim, 0.55, true)
	var skirt_mm := _multimesh(n, sty.skirt, 0.85, false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	add_child(body)
	var th := 0.3
	for i in n:
		var e: Array = eds[i]
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var nrm := Vector2(e[4], e[5])
		var len := a.distance_to(b) + 0.08
		var mid := (a + b) / 2.0 + nrm * th / 2.0
		var ang := -atan2(b.y - a.y, b.x - a.x)
		var basis := Basis(Vector3.UP, ang)
		wall_mm.multimesh.set_instance_transform(i, Transform3D(basis * Basis.from_scale(Vector3(len, 0.42, th)), Vector3(mid.x, 0.21, mid.y)))
		trim_mm.multimesh.set_instance_transform(i, Transform3D(basis * Basis.from_scale(Vector3(len + 0.03, 0.08, th + 0.08)), Vector3(mid.x, 0.46, mid.y)))
		skirt_mm.multimesh.set_instance_transform(i, Transform3D(basis * Basis.from_scale(Vector3(len + 0.05, 3.0, th + 0.15)), Vector3(mid.x + nrm.x * 0.05, -1.5, mid.y + nrm.y * 0.05)))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(len, 4.0, th)
		cs.shape = bs
		cs.transform = Transform3D(basis, Vector3(mid.x, 2.0, mid.y))
		body.add_child(cs)


func _multimesh(n: int, c: Color, rough: float, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = n
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = CharacterVisual.mat(c, rough)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _mesh(parent: Node3D, m: Mesh, mat: Material, y: float, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _obstacle(o: Dictionary, style: String) -> void:
	var g := StaticBody3D.new()
	g.collision_layer = 1
	g.position = Vector3(o.x, 0, o.z)
	add_child(g)
	var s: float = o.s
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = s
	shape.height = 3.0
	cs.shape = shape
	cs.position.y = 1.5
	g.add_child(cs)
	var C = CharacterVisual
	match style:
		"praca":
			if o.center:
				var stone := C.mat(Color("b8b1a5"), 0.85)
				var dk := C.mat(Color("8f897f"), 0.85)
				_mesh(g, C.cyl(s, s * 1.04, 0.45, 48), stone, 0.225)
				var water := C.mat(Color("6d9297"), 0.05, 0.0, 0.0)
				_mesh(g, C.cyl(s * 0.88, s * 0.88, 0.05, 48), water, 0.42, false)
				_mesh(g, C.cyl(s * 0.13, s * 0.17, 0.75, 20), dk, 0.78)
				_mesh(g, C.cyl(s * 0.3, s * 0.2, 0.12, 32), stone, 1.15)
				_mesh(g, C.cyl(s * 0.27, s * 0.27, 0.03, 32), water, 1.21, false)
				_fountain_spray(g, s)
			else:
				var stone2 := C.mat(Color("c2bcb0"), 0.85)
				var dk2 := C.mat(Color("9a948a"), 0.88)
				_mesh(g, C.cyl(s, s * 1.05, 0.18, 28), dk2, 0.09)
				_mesh(g, C.cyl(s * 0.64, s * 0.72, 1.1, 22), stone2, 0.73)
				_mesh(g, C.box(s * 1.45, 0.15, s * 1.45), dk2, 1.35)
				_mesh(g, C.cyl(s * 0.45, s * 0.5, 0.09, 20), C.mat(Color("a8946a"), 0.55, 0.5), 1.47)
		"porto":
			_dock_prop(g, o, s)
		_:
			if o.center:
				_mesh(g, C.cyl(s, s * 1.02, 0.4, 40), C.mat(Color("8a6f5a"), 0.9), 0.2)
				_mesh(g, C.cyl(s * 0.88, s * 0.88, 0.03, 40), C.mat(Color("5a4532"), 1.0), 0.41, false)
				var rng := RandomNumberGenerator.new()
				rng.seed = 7
				var cols := [Color("d9a7b8"), Color("f3f1ec"), Color("b9a3c9"), Color("e8d2b0")]
				for i in 26:
					var a := rng.randf() * TAU
					var d := rng.randf() * s * 0.74
					var fl := _mesh(g, C.sph(0.08 + rng.randf() * 0.05, false, 8), C.mat(cols[i % 4], 0.6), 0.48 + rng.randf() * 0.08, false)
					fl.position.x = cos(a) * d
					fl.position.z = sin(a) * d
				var bush := _mesh(g, C.sph(s * 0.4, false, 8), C.mat(Color("6b8763"), 0.9), 0.75)
				bush.scale = Vector3(1, 0.8, 1)
			else:
				_mesh(g, C.cyl(s * 0.22, s * 0.3, 0.85, 10), C.mat(Color("7a5532"), 0.9), 0.425)
				var greens := [Color("5f7a5a"), Color("6b8763"), Color("7a9470")]
				var rng2 := RandomNumberGenerator.new()
				rng2.seed = int(o.x * 70 + o.z * 13)
				for i in 4:
					var cm := SphereMesh.new()
					cm.radius = s * (0.62 + rng2.randf() * 0.25)
					cm.height = cm.radius * 1.8
					cm.radial_segments = 7
					cm.rings = 4
					var cmat := C.mat(greens[i % 3], 0.85)
					var c := _mesh(g, cm, cmat, 1.15 + i * 0.22 + rng2.randf() * 0.1)
					c.position.x = (rng2.randf() - 0.5) * s * 0.6
					c.position.z = (rng2.randf() - 0.5) * s * 0.6
					c.rotation = Vector3(rng2.randf() * 3.0, rng2.randf() * 3.0, 0)


func _fountain_spray(parent: Node3D, s: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 0.9
	p.position.y = 1.25
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 2.6
	p.initial_velocity_max = 3.4
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var m := SphereMesh.new()
	m.radius = 0.035
	m.height = 0.07
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	var mat := CharacterVisual.mat(Color("d6f2f7"), 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = mat
	parent.add_child(p)


func _pad(p: Dictionary) -> void:
	var tc: Color = GameData.TEAMS[p.k].color
	var g := Node3D.new()
	g.position = Vector3(p.x, float(p.get("y", 0.0)), p.z)
	add_child(g)
	var C = CharacterVisual
	var r: float = p.s
	_mesh(g, C.cyl(r, r, 0.04, 48), C.mat(Color("1c1b24"), 0.5), 0.02, false)
	_mesh(g, C.cyl(r - 0.17, r - 0.17, 0.05, 48), C.mat(tc, 0.35, 0.0, 0.25), 0.03, false)
	var ring := _mesh(g, C.torus(r - 0.6, r - 0.5), C.mat(Color("f3f1ec"), 0.5), 0.06, false)
	ring.scale = Vector3(1, 0.2, 1)
	var bar_mat := ShaderMaterial.new()
	bar_mat.shader = load("res://shaders/barrier.gdshader")
	bar_mat.set_shader_parameter("col", Color(tc, 0.4))
	bar_mat.set_shader_parameter("height", 1.0)
	var bm := CylinderMesh.new()
	bm.top_radius = r + 0.1
	bm.bottom_radius = r + 0.1
	bm.height = 1.0
	bm.cap_top = false
	bm.cap_bottom = false
	bm.radial_segments = 48
	_mesh(g, bm, bar_mat, 0.5, false)
	var sym_mesh: Mesh
	match int(p.k):
		0:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.42
			cone.height = 0.7
			cone.radial_segments = 3
			sym_mesh = cone
		1:
			sym_mesh = C.box(0.55, 0.55, 0.55)
		_:
			sym_mesh = C.sph(0.33, false, 20)
	var sym := _mesh(g, sym_mesh, C.mat(tc, 0.25, 0.0, 0.8), 1.9)
	_spinners.append(sym)
	# barreira física só para os outros times
	var body := StaticBody3D.new()
	body.collision_layer = 0
	body.set_collision_layer_value(3 + int(p.k), true)
	var cs := CollisionShape3D.new()
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = r
	cyl_shape.height = 4.0
	cs.shape = cyl_shape
	cs.position.y = 2.0
	body.add_child(cs)
	g.add_child(body)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 500.0
	for i in _spinners.size():
		var c := _spinners[i]
		c.rotation.y += delta * 1.2
		c.position.y = 1.9 + sin(t + i) * 0.08


# ---------------- objetos do cais ----------------
## Varia a forma visual dos obstáculos do porto (barril, pilha de caixotes, rolo de corda no palete)
## sem mudar posição nem colisão: a jogabilidade continua idêntica.
func _dock_prop(g: Node3D, o: Dictionary, s: float) -> void:
	var C = CharacterVisual
	var kind := int(absf(o.x * 7.31 + o.z * 3.17) * 10.0) % 3
	var iron := C.mat(Color("3d3a36"), 0.62, 0.45)
	if kind == 0:
		var h := 1.25 if s >= 0.85 else 1.0
		var tints := [Color("80654c"), Color("6f5a47"), Color("8a7a63")]
		var wood := _wood(tints[int(absf(o.x * 3.7)) % 3], 0, s)
		var body := _mesh(g, C.cyl(s * 0.9, s * 0.86, h, 28), wood, h / 2.0)
		body.scale = Vector3(1.0, 1.0, 1.0)
		_mesh(g, C.cyl(s * 0.84, s * 0.84, 0.04, 28), _wood(Color("5b4a3a"), 1, s), h + 0.005, false)
		for y in [h * 0.16, h * 0.84]:
			var t := _mesh(g, C.torus(s * 0.88, s * 0.95), iron, y, false)
			t.scale = Vector3(1, 0.5, 1)
	elif kind == 1:
		var a := s * 1.3
		var wood2 := _wood(Color("8c7a62"), 1, s)
		var b1 := BoxMesh.new()
		b1.size = Vector3(a, 0.82, a)
		var c1 := _mesh(g, b1, wood2, 0.41)
		c1.rotation.y = o.x
		var b2 := BoxMesh.new()
		b2.size = Vector3(a * 0.7, 0.62, a * 0.7)
		var c2 := _mesh(g, b2, _wood(Color("7a6852"), 1, s), 0.82 + 0.31)
		c2.rotation.y = o.x + 0.5
		c2.position.x = s * 0.12
	else:
		var pal := BoxMesh.new()
		pal.size = Vector3(s * 1.36, 0.16, s * 1.36)
		var pm := _mesh(g, pal, _wood(Color("756451"), 1, s), 0.08)
		pm.rotation.y = o.z
		var rope := C.mat(Color("b4a284"), 0.95)
		for i in 4:
			var t := _mesh(g, C.torus(s * 0.32, s * 0.66), rope, 0.26 + i * 0.13)
			t.scale = Vector3(1, 1.1, 1)
		_mesh(g, C.cyl(s * 0.3, s * 0.3, 0.6, 16), iron, 0.46)


var _wood_cache := {}


func _wood(c: Color, mode: int, _s: float) -> ShaderMaterial:
	var key := "%s_%d" % [c.to_html(), mode]
	if _wood_cache.has(key):
		return _wood_cache[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wood.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("noise_tex", _noise_tex())
	_wood_cache[key] = m
	return m


var _noise: NoiseTexture2D


func _noise_tex() -> NoiseTexture2D:
	if _noise == null:
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.05
		_noise.noise = fn
	return _noise


# ---------------- horizonte de Porto Matiz ----------------
## A cidade em volta da baía: morros com casario, um campanário como marco, e o cais com guindastes.
## Tudo distante, sem sombra, em lotes (MultiMesh) e com a paleta de cenário; a névoa faz as camadas.
const HOUSE_COLORS := [Color("b8925e"), Color("a8664f"), Color("6f8a84"), Color("a98073"), Color("c9b89a"), Color("7d8798"), Color("9c8a6a")]
const ROOF_COLORS := [Color("7e4636"), Color("6d4335"), Color("5e4a40")]
const HILLS := [[15.0, 168.0, 58.0, 40.0], [62.0, 156.0, 50.0, 30.0], [108.0, 176.0, 64.0, 48.0], [152.0, 160.0, 48.0, 28.0], [298.0, 170.0, 54.0, 34.0], [338.0, 152.0, 46.0, 26.0]]


func _skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var hill_mat := CharacterVisual.mat(Color("7c8268"), 0.97)
	var houses: Array = []
	var roofs: Array = []
	for hd in HILLS:
		var ang := deg_to_rad(float(hd[0]))
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var c := Vector3(dir.x * float(hd[1]), -3.0, dir.y * float(hd[1]))
		var sm := SphereMesh.new()
		sm.radius = hd[2]
		sm.height = hd[3] * 2.0
		sm.radial_segments = 28
		sm.rings = 12
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = hill_mat
		mi.position = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		for i in int(float(hd[2]) * 2.6):
			var off: Vector2 = (-dir * rng.randf_range(0.05, 0.9) + perp * rng.randf_range(-0.85, 0.85)) * hd[2]
			var hr: float = hd[2]
			var d2: float = off.length_squared() / (hr * hr)
			if d2 >= 0.9:
				continue
			var y: float = c.y + float(hd[3]) * sqrt(1.0 - d2)
			var w := rng.randf_range(3.5, 7.0)
			var hh := rng.randf_range(3.0, 8.0)
			var dd := rng.randf_range(3.5, 6.5)
			var pos := Vector3(c.x + off.x, y + hh * 0.5 - 1.2, c.z + off.y)
			var rot := Basis(Vector3.UP, -atan2(dir.y, dir.x) + rng.randf_range(-0.25, 0.25))
			houses.append([Transform3D(rot * Basis.from_scale(Vector3(w, hh, dd)), pos), HOUSE_COLORS[rng.randi() % HOUSE_COLORS.size()]])
			roofs.append([Transform3D(rot * Basis.from_scale(Vector3(w * 1.08, 0.7, dd * 1.1)), pos + Vector3(0, hh * 0.5 + 0.35, 0)), ROOF_COLORS[rng.randi() % ROOF_COLORS.size()]])
	_color_batch(houses)
	_color_batch(roofs)
	_landmark(HILLS[2])
	_quay(rng)


func _color_batch(items: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i][0])
		mm.set_instance_color(i, items[i][1])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Campanário no morro mais alto: o marco que diz "Porto Matiz" de qualquer lugar do mapa.
func _landmark(hd: Array) -> void:
	var ang := deg_to_rad(float(hd[0]))
	var dist: float = float(hd[1]) - 6.0
	var base := Vector3(cos(ang) * dist, -3.0 + float(hd[3]) - 1.0, sin(ang) * dist)
	var white := CharacterVisual.mat(Color("e3dccf"), 0.95)
	var roof := CharacterVisual.mat(Color("8f6f60"), 0.9)
	var tower := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(6.5, 24.0, 6.5)
	tower.mesh = tb
	tower.material_override = white
	tower.position = base + Vector3(0, 12.0, 0)
	tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tower)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 5.2
	cm.height = 7.0
	cm.radial_segments = 4
	cap.mesh = cm
	cap.material_override = roof
	cap.position = base + Vector3(0, 27.5, 0)
	cap.rotation.y = PI / 4.0
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cap)


## Cais distante com galpões, contêineres desbotados e guindastes, do lado aberto da baía.
func _quay(rng: RandomNumberGenerator) -> void:
	var items: Array = []
	var steel := CharacterVisual.mat(Color("6f645b"), 0.85, 0.2)
	for i in 9:
		var ang := deg_to_rad(205.0 + i * 8.0)
		var dir := Vector2(cos(ang), sin(ang))
		var rot := Basis(Vector3.UP, -ang)
		var pos := Vector3(dir.x * 112.0, -0.5, dir.y * 112.0)
		items.append([Transform3D(rot * Basis.from_scale(Vector3(8.0, 4.0, 16.0)), pos), Color("b9ab92")])
		if i % 3 == 1:
			items.append([Transform3D(rot * Basis.from_scale(Vector3(12.0, 7.0, 10.0)), pos + Vector3(dir.x, 0, dir.y) * 6.0 + Vector3(0, 5.5, 0)), Color("a8a196")])
		for k in 3:
			var cc: Color = [Color("8a7f6e"), Color("7d6f62"), Color("6d7a73"), Color("a28c6b")][rng.randi() % 4]
			items.append([Transform3D(rot * Basis.from_scale(Vector3(2.4, 2.4, 6.0)), pos + Vector3(0, 3.2 + k * 2.4, 0) + Vector3(-dir.y, 0, dir.x) * rng.randf_range(-2.5, 2.5)), cc])
	_color_batch(items)
	for i in 3:
		var ang := deg_to_rad(213.0 + i * 22.0)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-dir.z, 0, dir.x)
		var root := Node3D.new()
		root.position = dir * 108.0
		add_child(root)
		for leg in [-1.0, 1.0]:
			for fb in [-1.0, 1.0]:
				_box_at(root, Vector3(1.2, 20.0, 1.2), side * leg * 5.0 + dir * fb * 4.0 + Vector3(0, 10.0, 0), steel)
		_box_at(root, Vector3(1.6, 1.6, 34.0), Vector3(0, 21.0, 0), steel, -ang)
		_box_at(root, Vector3(12.0, 1.4, 1.4), Vector3(0, 20.0, 0), steel, -ang + PI / 2.0)


func _box_at(parent: Node3D, size: Vector3, pos: Vector3, m: Material, yaw := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
