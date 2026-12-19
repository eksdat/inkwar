extends Node3D
## ArtDirection_Review — laboratório visual fixo para comparar versões da arte.
## Mesma luz, mesmo mapa, mesmos personagens e as mesmas câmeras, sempre.
##
## No editor: abra scenes/art_direction_review.tscn e aperte F6.
## Em linha de comando (salva as capturas e fecha):
##   godot --path . --resolution 1600x900 res://scenes/art_direction_review.tscn -- --out=PASTA
## Na janela: teclas 1, 2 e 3 trocam a câmera; U mostra ou esconde a amostra de interface.

const MAP_INDEX := 1  # Orla do Cais
const SEED := 20261218
## nome, posição da câmera, alvo, campo de visão. A base do time 0 fica em z = -27,5 (setor virado para -z).
const SHOTS := [
	["lab_1_geral", Vector3(16.0, 24.0, -40.0), Vector3(0.0, 0.0, -6.0), 55.0],
	["lab_2_personagens", Vector3(1.6, 1.3, -11.0), Vector3(1.6, 0.7, -15.0), 42.0],
	["lab_3_tinta", Vector3(3.4, 0.6, -11.0), Vector3(-1.5, 0.0, -16.5), 55.0],
	["lab_4_rampa", Vector3(9.5, 3.4, -14.5), Vector3(3.7, 0.9, -21.5), 50.0],
	["lab_5_centro", Vector3(7.5, 4.5, -11.0), Vector3(0.0, 1.0, 0.0), 55.0],
	["lab_6_conteiner", Vector3(12.5, 2.2, -4.5), Vector3(7.0, 1.3, -12.3), 55.0],
]

var paint: PaintLayer
var arena: Arena
var cam: Camera3D
var ui: CanvasLayer


func _ready() -> void:
	Save.use_ephemeral()
	paint = PaintLayer.new()
	add_child(paint)
	arena = Arena.new()
	add_child(arena)
	arena.build(GameData.MAPS[MAP_INDEX], paint, 2, false)
	# o PaintLayer já é preparado dentro de Arena.build
	arena.ground_mat.set_shader_parameter("paint_tex", paint.tex)
	var tm := _arg("tonemap")
	if tm != "":
		arena.env.tonemap_mode = {"agx": Environment.TONE_MAPPER_AGX, "filmic": Environment.TONE_MAPPER_FILMIC, "aces": Environment.TONE_MAPPER_ACES}.get(tm, arena.env.tonemap_mode)
		if tm != "agx":
			arena.env.tonemap_exposure = 1.0
	_paint_samples()
	_characters()
	_ui_sample()
	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	_set_shot(0)
	var out := _arg("out")
	if out != "":
		_capture_all(out)


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


## Faixas de tinta dos 3 times, uma área disputada e respingos soltos.
func _paint_samples() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for k in 3:
		var x0 := -3.2 + k * 3.2
		for i in 14:
			paint.stamp(x0 + rng.randf_range(-0.9, 0.9), -16.6 - i * 0.32 + rng.randf_range(-0.2, 0.2), rng.randf_range(0.35, 0.75), k)
	for i in 26:
		paint.stamp(rng.randf_range(-4.0, 4.0), rng.randf_range(-14.0, -12.8), rng.randf_range(0.25, 0.6), i % 3)
	# tinta no topo e na lateral de um contêiner, e na rampa da base
	for i in 10:
		paint.stamp(rng.randf_range(5.0, 9.0), rng.randf_range(-13.5, -11.0), rng.randf_range(0.3, 0.6), 0, 2.6)
		paint.stamp(rng.randf_range(2.8, 4.6), rng.randf_range(-23.0, -20.0), rng.randf_range(0.3, 0.5), 1)
	for fi in paint.faces.size():
		for i in 4:
			paint.wall_stamp(fi, rng.randf_range(-1.0, 1.0), rng.randf_range(0.2, 1.8), rng.randf_range(0.2, 0.45), i % 3)
	# escorridos: tinta descendo das manchas e da borda de cima de cada parede
	var drips := InkDrips.new()
	drips.game = {"paint": paint}
	for fi in paint.faces.size():
		var f: Dictionary = paint.faces[fi]
		var d := PackedFloat32Array()
		for i in 3:
			var top: float = f.h - 0.04 if i == 0 else rng.randf_range(0.8, f.h - 0.1)
			d.append_array([fi, rng.randf_range(-f.w * 0.4, f.w * 0.4), top, rng.randf_range(0.05, 0.09), rng.randf_range(0.4, top - 0.05), i % 3])
		drips.add_batch(d)
	for _i in 200:
		drips._process(1.0 / 30.0)
	drips.free()
	paint.tex.update(paint.img)
	paint.wall_tex.update(paint.wall_img)


func _characters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var weapons := [0, 1, 4]
	for k in 3:
		var app: Dictionary = GameData.random_app(rng)
		app.body = "f" if k != 1 else "m"
		var v := CharacterVisual.new()
		add_child(v)
		v.build(app, k, GameData.FINISHES[k].c, weapons[k], false)
		v.position = Vector3(-0.8 + k * 2.4, 0.0, -15.0)
		v.rotation.y = 0.15 + deg_to_rad(-8.0 + k * 8.0)
		v.animate(0.016, 0.0, 0.0, 0.7, false, 0.0, false, 0.0)


## Amostra de interface com o tema do jogo: título, texto, botões e os 3 times.
func _ui_sample() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	ui.add_child(root)
	var p := UiKit.panel(20)
	p.position = Vector2(1080, 40)
	p.custom_minimum_size = Vector2(480, 0)
	root.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	v.add_child(UiKit.title("Arsenal", 44))
	v.add_child(UiKit.label("Latas Gêmeas: dois jatos alternados e um giro rápido no deslize.", 18))
	var h := UiKit.hbox(10)
	v.add_child(h)
	h.add_child(UiKit.button("Equipar", Callable(), true))
	h.add_child(UiKit.button("Voltar"))
	var t := UiKit.hbox(14)
	v.add_child(t)
	for k in 3:
		t.add_child(UiKit.label("%s %s" % [GameData.TEAMS[k].sym, GameData.TEAMS[k].name], 22, GameData.TEAMS[k].color, UiKit.font_bold))


func _set_shot(i: int) -> void:
	var s: Array = SHOTS[i]
	cam.fov = s[3]
	cam.global_transform = Transform3D(Basis.looking_at(s[2] - s[1], Vector3.UP), s[1])
	ui.visible = false


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_1: _set_shot(0)
			KEY_2: _set_shot(1)
			KEY_3: _set_shot(2)
			KEY_U: ui.visible = not ui.visible


func _capture_all(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for _i in 4:
		await RenderingServer.frame_post_draw
	for i in SHOTS.size():
		_set_shot(i)
		for _j in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, SHOTS[i][0]])
	# close de uma lateral de contêiner com escorridos (o maior contêiner do setor do time 0)
	var best := -1
	var area := 0.0
	for fi in paint.faces.size():
		var f: Dictionary = paint.faces[fi]
		var b: Dictionary = arena.geo.blocks[f.b]
		if b.kind == "container" and (f.c as Vector2).y < -8.0 and f.w * f.h > area:
			area = f.w * f.h
			best = fi
	if best >= 0:
		var f2: Dictionary = paint.faces[best]
		var c3 := Vector3(f2.c.x, 1.2, f2.c.y)
		var n3 := Vector3(f2.n.x, 0, f2.n.y)
		cam.fov = 55.0
		cam.global_transform = Transform3D(Basis.looking_at(-n3 + Vector3(0, -0.05, 0), Vector3.UP), c3 + n3 * 4.0 + Vector3(0, 0.3, 0))
		for _j in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/lab_7_escorrido.png" % out)
	get_tree().quit()
