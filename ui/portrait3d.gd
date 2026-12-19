class_name Portrait3D
extends SubViewportContainer
## Prévia 3D de um personagem num pedestal. Arraste para girar.

var vp: SubViewport
var holder: Node3D
var cam: Camera3D
var visual: CharacterVisual
var auto_spin := true
var angle := -0.45
var _drag := false
var _vel := 0.0
var _key := ""
var close := false
var puddle: MeshInstance3D


func _init(size_px := Vector2i(420, 520), closeup := false) -> void:
	close = closeup
	stretch = true
	custom_minimum_size = Vector2(size_px)
	vp = SubViewport.new()
	vp.size = size_px
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8f8aa8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 30, 0)
	key.light_energy = 1.35
	key.light_color = Color("fff1de")
	key.shadow_enabled = true
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.7
	rim.light_color = Color("9fd3ff")
	vp.add_child(rim)
	puddle = MeshInstance3D.new()
	puddle.position.y = 0.004
	vp.add_child(puddle)
	var shade := MeshInstance3D.new()
	shade.mesh = splat_mesh(0.95, 11)
	shade.material_override = CharacterVisual.mat(Color(0.02, 0.02, 0.03, 0.55), 1.0)
	(shade.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.position = Vector3(0.05, 0.001, 0.06)
	vp.add_child(shade)
	holder = Node3D.new()
	vp.add_child(holder)
	cam = Camera3D.new()
	vp.add_child(cam)
	_frame()


func _frame() -> void:
	var pos := Vector3(0, 0.95, 3.9) if close else Vector3(0, 1.0, 4.2)
	var target := Vector3(0, 0.5, 0) if close else Vector3(0, 0.62, 0)
	cam.fov = 28 if close else 22
	cam.transform = Transform3D(Basis.looking_at(target - pos, Vector3.UP), pos)


func set_char(app: Dictionary, team: int, fin: int, wi: int) -> void:
	var key := JSON.stringify([app, team, fin, wi])
	if key == _key:
		return
	_key = key
	if visual:
		visual.queue_free()
	visual = CharacterVisual.new()
	holder.add_child(visual)
	puddle.mesh = splat_mesh(0.9, 3)
	var m := CharacterVisual.mat(GameData.TEAMS[team].color, 0.18)
	puddle.material_override = m
	visual.build(app, team, GameData.FINISHES[fin].c, wi, false)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		_vel = 0.0
	elif e is InputEventMouseMotion and _drag:
		angle += e.relative.x * 0.012
		_vel = e.relative.x * 0.012


func _process(delta: float) -> void:
	if not _drag:
		if absf(_vel) > 0.0005:
			angle += _vel
			_vel *= 0.92
		elif auto_spin:
			angle += delta * 0.35
	holder.rotation.y = angle
	if visual:
		visual.set_motion(Vector3.ZERO, true, false, -0.15)
		visual.animate(delta, 0.0, 0.0, 0.8, false, 0.0, false, 0.0)


## Foto do personagem (para o resultado da partida).
func snapshot() -> Texture2D:
	return vp.get_texture()


## Poça de tinta achatada: contorno ondulado e gotas em volta.
static func splat_mesh(r: float, seed: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var blob := func(c: Vector3, rad: float, n: int, wob: float) -> void:
		var ph := rng.randf() * TAU
		var pts: Array[Vector3] = []
		for i in n:
			var a := TAU * i / n
			var w := 1.0 + wob * (sin(a * 5.0 + ph) * 0.6 + sin(a * 9.0 + ph * 2.0) * 0.4)
			pts.append(c + Vector3(cos(a), 0, sin(a)) * rad * w)
		for i in n:
			st.add_vertex(c)
			st.add_vertex(pts[(i + 1) % n])
			st.add_vertex(pts[i])
	blob.call(Vector3.ZERO, r * 0.78, 48, 0.12)
	for i in 7:
		var a := rng.randf() * TAU
		var d := r * rng.randf_range(0.85, 1.15)
		blob.call(Vector3(cos(a) * d, 0, sin(a) * d), r * rng.randf_range(0.05, 0.12), 14, 0.08)
	return st.commit()
