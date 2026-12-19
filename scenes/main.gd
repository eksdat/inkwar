extends Node
## Fluxo do jogo: menu -> partida -> resultado -> menu/sala.
##
## Opções de linha de comando (depois de "--"):
##   --server [--port=24680]      servidor dedicado, sem tela (use com --headless)
##   --join=IP:PORTA [--name=Nome] entra direto numa sala
##   --autostart=N                se for o líder, começa quando houver N jogadores na sala
##   --autotest [--dur=40] [--map=0] [--shots=CAMINHO]  partida solo automática (para testes)
##   --bot                        o seu jogador é controlado por um bot (para testes)
##   --review=PASTA [--map=1]     direção de arte: partida solo com bot e as 7 capturas padrão
##   --menushot=PASTA             salva uma captura de cada tela do menu e fecha
##   --presence-tour              passa por todos os estados do Rich Presence (use com tools/fake_discord.py)

var ui: CanvasLayer
var menu: MainMenu
var match_node: Match
var results: ResultsScreen
var args := {}
var _shot_t := 0.0
var _shot_n := 0
var _quit_after_results := false


func _ready() -> void:
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	args = _parse_args()
	if args.has("autotest") or args.has("bot") or args.has("server") or args.has("review") or args.has("menushot") or args.has("presence-tour"):
		Save.use_ephemeral()
	Net.match_started.connect(_on_match_started)
	Net.session_ended.connect(_on_session_ended)
	if args.has("name") and Save.valid_name(str(args.name)):
		Save.data.profile.name = str(args.name)
	if args.has("server"):
		Net.dedicated = true
		var port := int(args.get("port", Net.DEFAULT_PORT))
		if Net.host(port) != OK:
			printerr(Net.status)
			get_tree().quit(1)
			return
		print("[InkWar] Servidor dedicado na porta %d. O primeiro a entrar vira o líder da sala." % port)
		Net.lobby_updated.connect(func() -> void: print("[InkWar] Jogadores na sala: %d" % Net.players.size()))
		return
	_show_menu("home")
	if args.has("menushot"):
		_run_menushot(str(args.menushot))
	if args.has("presence-tour"):
		_run_presence_tour()
	if args.has("join"):
		var parts := str(args.join).split(":")
		var port2 := int(parts[1]) if parts.size() > 1 else Net.DEFAULT_PORT
		Net.join(parts[0], port2)
		menu.show_screen("online")
	if args.has("autostart") or args.has("bot"):
		_quit_after_results = true
	if args.has("autostart"):
		Net.lobby_updated.connect(_maybe_autostart)
	if args.has("review"):
		Net.start_solo()
		Net.cfg.dur = 180
		Net.cfg.map = int(args.get("map", 1))
		Net.cfg.diff = 1
		Net.request_start()
	if args.has("autotest"):
		_quit_after_results = true
		Net.start_solo()
		Net.cfg.dur = int(args.get("dur", 40))
		Net.cfg.map = int(args.get("map", 0))
		Net.cfg.diff = 1
		Net.request_start()


func _parse_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else true
	return out


func _maybe_autostart() -> void:
	if Net.is_leader() and not Net.in_match and Net.players.size() >= int(args.autostart):
		if args.has("dur") and int(Net.cfg.dur) != int(args.dur):
			var c := Net.cfg.duplicate()
			c.dur = int(args.dur)
			Net.request_cfg(c)
			return
		Net.request_start()


func _clear() -> void:
	for n in [menu, match_node, results]:
		if n and is_instance_valid(n):
			n.queue_free()
	menu = null
	match_node = null
	results = null
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_menu(screen: String, msg := "") -> void:
	_clear()
	menu = MainMenu.new()
	ui.add_child(menu)
	menu.start_solo.connect(_start_solo)
	menu.show_screen(screen, msg)


func _start_solo() -> void:
	Net.start_solo()
	Net.request_start()


func _on_match_started(roster: Array, cfg: Dictionary) -> void:
	_clear()
	match_node = Match.new()
	add_child(match_node)
	match_node.setup(roster, cfg)
	match_node.finished.connect(_on_finished)
	if (args.has("autotest") or args.has("bot") or args.has("review") or args.has("presence-tour")) and match_node.me:
		match_node.me.is_bot = true
		match_node.me.brain = BotBrain.new(match_node.me, match_node)
	if args.has("review"):
		_run_review(str(args.review))


func _on_finished(res: Dictionary) -> void:
	if Net.dedicated:
		print("[InkWar] Partida encerrada. Pontos por time: %s" % str(res.counts))
		if match_node:
			match_node.queue_free()
			match_node = null
		return
	if args.has("autotest") and match_node:
		print("[InkWar] Gotas de tinta enviadas: %d (%.0f por segundo)" % [match_node.stamps_sent, match_node.stamps_sent / maxf(1.0, float(match_node.dur))])
	await get_tree().process_frame
	_clear()
	results = ResultsScreen.new()
	ui.add_child(results)
	results.setup(res)
	results.done.connect(_after_results)
	if _quit_after_results:
		# Em teste de rede, os clientes saem em momentos diferentes: duas saídas no mesmo
		# instante fazem o próprio Godot (retransmissão do servidor) registrar um erro inofensivo.
		var wait_s := 2.5 if (not Net.online or Net.is_leader()) else 4.0
		await get_tree().create_timer(wait_s).timeout
		_screenshot("resultado")
		print("[InkWar] Teste: partida terminou. Pontos por time: %s" % str(res.counts))
		var tot := maxf(1.0, float(res.total))
		var cov := 0.0
		for c in res.counts:
			cov += float(c)
		print("[InkWar] Mapa pintado: %.1f%% (por time: %.1f%%, %.1f%%, %.1f%%)" % [100.0 * cov / tot, 100.0 * res.counts[0] / tot, 100.0 * res.counts[1] / tot, 100.0 * res.counts[2] / tot])
		get_tree().quit()


func _after_results() -> void:
	_show_menu("lobby" if Net.online else "home")


## Chamado pelo menu de pausa ("Sair da partida").
func quit_match() -> void:
	if Net.online:
		Net.leave("Você saiu da partida.")
	else:
		Net.in_match = false
		_show_menu("home")


func _on_session_ended(reason: String) -> void:
	if Net.dedicated:
		return
	if match_node or results or menu == null:
		_show_menu("online", reason)


func _process(delta: float) -> void:
	if not args.has("shots") or DisplayServer.get_name() == "headless":
		return
	if match_node and match_node.phase == "play":
		_shot_t -= delta
		if _shot_t <= 0.0:
			_shot_t = 6.0
			_screenshot("partida_%02d" % _shot_n)
			_shot_n += 1


func _screenshot(tag: String) -> void:
	if not args.has("shots") or DisplayServer.get_name() == "headless":
		return
	var dir := str(args.shots)
	DirAccess.make_dir_recursive_absolute(dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [dir, tag])


# ---------------- capturas padrão de direção de arte ----------------
## --review=PASTA [--map=1]: joga 30 s com bots, congela a partida e salva as 7 capturas padrão,
## sempre com os mesmos ângulos e a mesma luz, para comparar versões da arte.
func _run_review(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var vp := get_viewport()
	vp.disable_3d = true  # aquecimento rápido: a partida roda sem desenhar o 3D
	while match_node == null or match_node.phase != "play" or match_node.t < 30.0:
		await get_tree().process_frame
	# espera o jogador estar vivo e com a câmera livre (até 20 s a mais)
	while match_node.t < 50.0 and not (match_node.me.alive and match_node.me.shield <= 0.0 and not match_node.me.in_own_pad() and match_node.me.global_position.length() < 11.0 and _review_clear_dir(match_node, match_node.me.global_position, -match_node.rig.cam.global_transform.basis.z.slide(Vector3.UP).normalized() * -1.0, 3.0).dot(-match_node.rig.cam.global_transform.basis.z.slide(Vector3.UP).normalized() * -1.0) > 0.99):
		await get_tree().process_frame
	vp.disable_3d = false
	get_tree().paused = true
	var m: Match = match_node
	var me: Player = m.me
	if args.has("swim"):
		# --swim: congela o jogador na forma de nado, para conferir a gota no jogo
		me.swim_form = true
		for _i in 12:
			me._update_swim(0.1, 4.0)
	var cam := Camera3D.new()
	m.add_child(cam)
	var head := me.global_position + Vector3(0, 0.95, 0)
	var face := _review_clear_dir(m, me.global_position, Vector3(sin(me.yaw), 0, cos(me.yaw)), 3.4)
	var cluster := _review_cluster(m)
	var away := Vector3(cluster.x, 0, cluster.z).normalized() if Vector2(cluster.x, cluster.z).length() > 1.0 else Vector3(0, 0, 1)
	var ink_dir := _review_clear_dir(m, Vector3.ZERO, Vector3(cos(GameData.base_ang(0) + PI / 3.0), 0, sin(GameData.base_ang(0) + PI / 3.0)), 6.5)
	var ink_from := ink_dir * 6.5 + Vector3(0, 1.7, 0)
	var shots := [
		["1_mapa", Vector3(0, 40, 36), Vector3(0, 0, 3), 55.0, false, false],
		["2_personagem_proximo", head + face * 1.4 + Vector3(0, 0.1, 0), head, 40.0, false, false],
		["3_personagem_medio", me.global_position + face * 3.4 + Vector3(0, 1.1, 0), me.global_position + Vector3(0, 0.65, 0), 45.0, false, false],
		["4_arma_em_uso", Vector3.ZERO, Vector3.ZERO, 0.0, true, false],
		["5_tinta_no_ambiente", ink_from, Vector3(ink_from.x * 0.1, 0.0, ink_from.z * 0.1), 55.0, false, false],
		["6_combate", cluster + away * 9.0 + Vector3(0, 4.5, 0), cluster + Vector3(0, 0.6, 0), 50.0, false, false],
		["7_hud", Vector3.ZERO, Vector3.ZERO, 0.0, true, true],
	]
	for s in shots:
		if s[4]:
			m.rig.cam.current = true
		else:
			cam.fov = s[3]
			cam.global_transform = Transform3D(Basis.looking_at(s[2] - s[1], Vector3.UP), s[1])
			cam.current = true
		if m.hud:
			m.hud.visible = s[5]
		for _i in 4:
			await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [dir, s[0]])
	print("[InkWar] Capturas de direção de arte salvas em %s" % dir)
	get_tree().quit()


## Ponto com mais jogadores por perto (para a captura de combate).
func _review_cluster(m: Match) -> Vector3:
	var best := Vector3.ZERO
	var best_n := -1
	for a in m.players.values():
		if not a.alive:
			continue
		var n := 0
		for b in m.players.values():
			if b.alive and a.global_position.distance_to(b.global_position) < 7.0:
				n += 1
		if n > best_n:
			best_n = n
			best = a.global_position
	return best


## Direção (a partir de "center") em que a câmera, a "dist" metros, enxerga sem obstáculo no caminho.
## Tenta a direção pedida e depois gira de 30 em 30 graus.
func _review_clear_dir(m: Match, center: Vector3, want: Vector3, dist: float) -> Vector3:
	for k in 12:
		var ang := (k + 1) / 2 * (1 if k % 2 == 0 else -1) * deg_to_rad(30.0)
		var d := want.rotated(Vector3.UP, ang).normalized()
		var clear := true
		for i in range(1, 13):
			var q := center + d * dist * (i / 12.0)
			if m.geo.obstacle_at(q.x, q.z, 0.9) != -1:
				clear = false
				break
		if clear:
			return d
	return want


## --menushot=PASTA: abre cada tela do menu, espera o personagem assentar e salva a imagem.
func _run_menushot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var i := 0
	for sname in ["home", "solo", "char", "arsenal", "options", "help", "online"]:
		menu.show_screen(sname)
		for _f in 24:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%d_%s.png" % [dir, i, sname])
		i += 1
	print("[InkWar] Capturas do menu salvas em %s" % dir)
	get_tree().quit()


## --presence-tour: passa por todos os estados que o Rich Presence mostra (menu, opções, partida
## solo, resultado, sala, partida online, resultado) e fecha como o botão "Sair do jogo".
## As pausas são em tempo real, maiores que o intervalo mínimo entre envios ao Discord.
func _run_presence_tour() -> void:
	print("[InkWar] Tour: menu")
	await _tour_wait(5.0)
	print("[InkWar] Tour: opções")
	menu.show_screen("options")
	await _tour_wait(4.5)
	print("[InkWar] Tour: opção do Discord desligada e ligada de novo")
	Save.data.settings.discord = false
	await _tour_wait(4.0)
	Save.data.settings.discord = true
	await _tour_wait(5.0)
	print("[InkWar] Tour: personagem")
	menu.show_screen("char")
	await _tour_wait(4.5)
	print("[InkWar] Tour: partida solo")
	Net.start_solo()
	Net.cfg.dur = 15
	Net.cfg.map = 1
	Net.request_start()
	await _tour_until_results()
	print("[InkWar] Tour: resultado solo")
	await _tour_wait(5.0)
	results.done.emit()
	await _tour_wait(4.5)
	print("[InkWar] Tour: sala")
	if Net.host(24790) != OK:
		print("[InkWar] Tour: não abriu a sala")
	await _tour_wait(5.0)
	print("[InkWar] Tour: partida online")
	Net.cfg.dur = 15
	Net.cfg.map = 0
	Net.request_start()
	await _tour_until_results()
	print("[InkWar] Tour: resultado online")
	await _tour_wait(5.0)
	print("[InkWar] Tour: saindo")
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _tour_wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _tour_until_results() -> void:
	var waited := 0.0
	while results == null and waited < 400.0:
		await _tour_wait(0.5)
		waited += 0.5
