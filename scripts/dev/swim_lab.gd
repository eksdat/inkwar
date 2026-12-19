extends Node3D
## Laboratório da forma de nado: a gota ao lado do personagem, parada, nadando e afundada na tinta.
## godot --path . res://scenes/dev/swim_lab.tscn -- --out=PASTA

func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = Arena.make_environment(2)
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_m := StandardMaterial3D.new()
	floor_m.albedo_color = Color("b3ada2")
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	fl.mesh = pm
	fl.material_override = floor_m
	add_child(fl)
	# poça de tinta do time sob a gota afundada
	var ink := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.4
	cm.bottom_radius = 1.4
	cm.height = 0.02
	ink.mesh = cm
	var im := StandardMaterial3D.new()
	im.albedo_color = GameData.TEAMS[1].color
	im.roughness = 0.15
	ink.material_override = im
	ink.position = Vector3(1.6, 0.01, 0)
	add_child(ink)
	var cv := CharacterVisual.new()
	add_child(cv)
	cv.build({"body": "f", "skin": 2, "hair": "longo", "hairc": 1, "outfit": "moletom", "outc": 2, "acc": "nada"}, 1, Color("d0d0d0"), 0, false)
	cv.position = Vector3(-1.6, 0, 0)
	cv.rotation.y = 0.5
	var states := [[Vector3(0, 0, 0), 0.0, false], [Vector3(1.6, 0, 0), 6.0, true]]
	for st in states:
		var s := SwimForm.new()
		add_child(s)
		s.build(GameData.TEAMS[1].color)
		s.position = st[0]
		s.rotation.y = 0.6
		for _i in 30:
			s.animate(1.0 / 30.0, st[1], st[2], false, st[2], self, 0.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	cam.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0.4, 0) - Vector3(0.2, 2.0, 4.6), Vector3.UP), Vector3(0.2, 2.0, 4.6))
	cam.current = true
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	if out != "":
		for _i in 6:
			await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(out)
		get_viewport().get_texture().get_image().save_png(out + "/swim.png")
		get_tree().quit()
