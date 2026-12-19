extends SceneTree
## Ferramenta de desenvolvimento: abre o jogo e salva capturas dos menus.
## Uso: godot --path . --script res://tools/shots.gd -- --out=/caminho

var out := "user://shots"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/main.tscn")
	_run()

func _shot(tag: String) -> void:
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [out, tag])

func _run() -> void:
	await create_timer(1.5).timeout
	var main = current_scene
	await _shot("menu_home")
	for s in ["solo", "char", "arsenal", "options", "online", "help"]:
		main.menu.show_screen(s)
		await _shot("menu_" + s)
	quit()
