extends Node3D
## Laboratório de personagens: três Matiz em poses diferentes, com capturas para conferir o visual.
## Uso: godot --path . res://scenes/dev/character_lab.tscn -- --out=PASTA
# Teste visual dos personagens novos (não faz parte do projeto).
var n := 0
var chars: Array = []
var cam: Camera3D
var out := "/home/claude/art/chars"
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var w := Node3D.new()
	add_child(w)
	var we := WorldEnvironment.new()
	we.environment = Arena.make_environment(2)
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -38, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	w.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	g.mesh = pm
	g.material_override = CharacterVisual.mat(Color("b5b0a6"), 0.9)
	w.add_child(g)
	var specs := [
		[{"body": "f", "skin": 1, "hair": "longo", "hairc": 3, "outfit": "moletom", "outc": 4, "acc": "nada"}, 0, 0, Vector3(-1.6, 0, 0), 0.0],
		[{"body": "m", "skin": 4, "hair": "raspado", "hairc": 0, "outfit": "camiseta", "outc": 1, "acc": "bone"}, 1, 5, Vector3(0, 0, 0), 3.5],
		[{"body": "f", "skin": 3, "hair": "coques", "hairc": 6, "outfit": "bermuda", "outc": 3, "acc": "fones"}, 2, 2, Vector3(1.6, 0, 0), 0.0],
	]
	for s in specs:
		var v := CharacterVisual.new()
		w.add_child(v)
		v.position = s[3]
		v.build(s[0], s[1], GameData.FINISHES[0].c, s[2])
		v.rotation.y = 0.35
		chars.append([v, s[4]])
	cam = Camera3D.new()
	w.add_child(cam)
	cam.fov = 40
	cam.position = Vector3(0.6, 1.25, 4.6)
	cam.look_at(Vector3(0, 0.62, 0))
	cam.current = true
	DirAccess.make_dir_recursive_absolute(out)
func _process(delta: float) -> void:
	n += 1
	if n % 10 == 0:
		print("[lab] quadro ", n, " ", Time.get_ticks_msec())
	for c in chars:
		var v: CharacterVisual = c[0]
		var sp: float = c[1]
		v.set_motion(Vector3(sin(v.rotation.y), 0, cos(v.rotation.y)) * sp, true, false, 0.0)
		v.animate(delta, sp, 1.0 if n % 40 == 0 else 0.0, 0.7, false, 0.0, false, 0.0)
	if n == 45:
		get_viewport().get_texture().get_image().save_png(out + "/a_front.png")
	if n == 50:
		cam.position = Vector3(-3.2, 1.1, -2.6)
		cam.look_at(Vector3(0, 0.6, 0))
	if n == 60:
		get_viewport().get_texture().get_image().save_png(out + "/b_back.png")
	if n == 62:
		cam.position = Vector3(1.7, 1.15, 1.1)
		cam.fov = 30
		cam.look_at(Vector3(1.6, 0.95, 0))
	if n == 72:
		get_viewport().get_texture().get_image().save_png(out + "/c_face.png")
		get_tree().quit()

