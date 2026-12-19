class_name MainMenu
extends Control
## Menus: início, solo, online (criar/entrar), sala, personagem, arsenal, opções e ajuda.
## Fundo de asfalto com tinta dos três times. À esquerda fica o personagem em 3D;
## no início, os botões ficam soltos sobre o asfalto; nas outras telas, num cartaz de papel.

signal start_solo

var screen := "home"
var content: VBoxContainer
var right: PanelContainer
var preview: Portrait3D
var plate: PanelContainer
var plate_name: Label
var plate_gear: Label
var lvl_l: Label
var xp_bar: ProgressBar
var xp_l: Label
var status_msg := ""
var _hist: Array = []
var _name_err: Label
var _bg_mat: ShaderMaterial


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = load("res://shaders/menu_bg.gdshader")
	for k in 3:
		_bg_mat.set_shader_parameter(["team_a", "team_b", "team_c"][k], GameData.TEAMS[k].color)
	_bg_mat.set_shader_parameter("base", UiKit.BG)
	_bg_mat.set_shader_parameter("accent", UiKit.ACCENT)
	bg.material = _bg_mat
	bg.resized.connect(func() -> void: _bg_mat.set_shader_parameter("res", bg.size))
	add_child(bg)

	var outer := MarginContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 30 if side != "top" else 20)
	add_child(outer)
	var col := UiKit.vbox(10)
	outer.add_child(col)

	# barra de cima: logotipo e o seu nível
	var top := UiKit.hbox(14)
	col.add_child(top)
	var logo := UiKit.hbox(0)
	logo.add_child(UiKit.outlined("Ink", 58, UiKit.LIGHT, null, 14))
	logo.add_child(UiKit.outlined("War", 58, UiKit.ACCENT, null, 14))
	top.add_child(UiKit.tilt(logo, -3.0))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var chip := UiKit.dark_panel(12)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(chip)
	var ch := UiKit.hbox(12)
	chip.add_child(ch)
	lvl_l = UiKit.label("", 20, UiKit.INK, UiKit.font_title)
	lvl_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	lvl_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl_l.add_theme_stylebox_override("normal", UiKit.sb(UiKit.ACCENT, 10, 3, Color(0, 0, 0), 12))
	ch.add_child(lvl_l)
	var xpv := UiKit.vbox(3)
	xpv.alignment = BoxContainer.ALIGNMENT_CENTER
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(200, 12)
	xp_bar.show_percentage = false
	xpv.add_child(xp_bar)
	xp_l = UiKit.label("", 15, UiKit.LIGHT_MUTE, UiKit.font_bold)
	xpv.add_child(xp_l)
	ch.add_child(xpv)

	var body := UiKit.hbox(30)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := UiKit.vbox(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	body.add_child(left)
	preview = Portrait3D.new(Vector2i(560, 640))
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(preview)
	plate = UiKit.panel(14)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.custom_minimum_size = Vector2(340, 0)
	var pv := UiKit.vbox(0)
	plate.add_child(pv)
	plate_name = UiKit.title("", 34)
	plate_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(plate_name)
	plate_gear = UiKit.label("", 16, UiKit.MUTE, UiKit.font_bold)
	plate_gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(plate_gear)
	left.add_child(UiKit.tilt(plate, -2.0))

	right = PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	body.add_child(right)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	content = UiKit.vbox(16)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	Net.lobby_updated.connect(_on_lobby)
	Net.session_started.connect(func() -> void: show_screen("lobby"))
	Net.session_ended.connect(_on_session_ended)
	refresh_top()


func refresh_top() -> void:
	var L: Dictionary = GameData.level_info(Save.data.xp)
	lvl_l.text = "Nível %d" % L.l
	xp_bar.max_value = L.need
	xp_bar.value = L.into
	xp_l.text = "%d de %d XP para o próximo" % [L.into, L.need]
	var p: Dictionary = Save.data.profile
	var ld: Dictionary = Save.data.load
	plate_name.text = p.name
	var w: Dictionary = GameData.WEAPONS[ld.w]
	plate_gear.text = "%s%s, tanque %d" % [w.name, (" (%s)" % GameData.MODS[ld.mod].n) if ld.mod > 0 else "", ld.tank]
	preview.set_char(p, 1, ld.fin, ld.w)


func show_screen(s: String, msg := "") -> void:
	screen = s
	if msg != "":
		status_msg = msg
	UiKit.clear(content)
	# no início os botões ficam direto no asfalto; nas outras telas, num cartaz de papel
	if s == "home":
		right.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		right.add_theme_stylebox_override("panel", UiKit.sb(UiKit.CARD, 22, 4, UiKit.LINE, 26))
	match s:
		"home": _home()
		"solo": _solo()
		"online": _online()
		"lobby": _lobby()
		"char": _char()
		"arsenal": _arsenal()
		"options": _options()
		"help": _help()
	refresh_top()
	_focus_first()


## Título da tela numa tira de fita preta, colada meio torta no cartaz.
func _header(t: String) -> void:
	var tape := PanelContainer.new()
	tape.add_theme_stylebox_override("panel", UiKit.sb(UiKit.INK, 6, 0, Color.TRANSPARENT, 18))
	tape.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tape.add_child(UiKit.title(t, 38, UiKit.ACCENT))
	content.add_child(UiKit.tilt(tape, -1.5))


func _focus_first() -> void:
	await get_tree().process_frame
	for c in _all_buttons(content):
		if c.visible and not c.disabled:
			c.grab_focus()
			return


func _all_buttons(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_all_buttons(c))
	return out


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and screen != "home" and screen != "lobby":
		show_screen("home")
		get_viewport().set_input_as_handled()
	if screen == "arsenal" and e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.keycode
		if k >= KEY_0 and k <= KEY_9:
			var n := k - KEY_0
			Save.data.load.w = 9 if n == 0 else n - 1
			Save.save_data()
			show_screen("arsenal")


func _back_row() -> HBoxContainer:
	var r := UiKit.hbox(10)
	r.add_child(UiKit.button("Voltar", func() -> void: show_screen("home")))
	return r


func _section(t: String) -> void:
	content.add_child(UiKit.label(t, 17, UiKit.MUTE, UiKit.font_bold))


# ---------------- telas ----------------

func _home() -> void:
	var head := UiKit.outlined("Pinte mais chão que os outros dois times.", 40, UiKit.LIGHT, null, 12)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(head)
	content.add_child(UiKit.outlined("Partidas de 4 contra 4 contra 4. No fim, ganha quem pintou mais.", 19, UiKit.LIGHT_MUTE, UiKit.font_bold, 6))
	if status_msg != "":
		var st := UiKit.label(status_msg, 18, UiKit.INK, UiKit.font_bold)
		st.add_theme_stylebox_override("normal", UiKit.sb(UiKit.ACCENT, 10, 3, UiKit.LINE, 14))
		content.add_child(UiKit.tilt(st, -1.0))
		status_msg = ""
	content.add_child(UiKit.spacer(4))
	content.add_child(_big("Jogar", "Partida com bots", func() -> void: show_screen("solo"), true, 1, -1.2))
	content.add_child(_big("Online", "Crie uma sala ou entre na de um amigo", func() -> void: show_screen("online"), false, 0, 0.8))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	content.add_child(grid)
	var items := [["Personagem", "Visual e roupa", "char", 2, -0.8], ["Arsenal", "Armas e tanque", "arsenal", 1, 0.9], ["Opções", "Controles, som e tela", "options", 0, 0.6], ["Como jogar", "Regras e comandos", "help", 2, -0.7]]
	for it in items:
		var target: String = it[2]
		var b := _big(it[0], it[1], func() -> void: show_screen(target), false, it[3], it[4], 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	var bottom := UiKit.hbox(14)
	content.add_child(bottom)
	var quit_game := func() -> void:
		# avisa os nós de que o jogo vai fechar (é o mesmo aviso do X da janela), depois fecha
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		get_tree().quit()
	var quit := UiKit.button("Sair do jogo", quit_game, false, 17)
	quit.custom_minimum_size = Vector2(170, 44)
	bottom.add_child(quit)
	var r: Dictionary = Save.data.rec
	var rec := UiKit.outlined("%d partidas, %d vitórias, %d MVP, %d mérito" % [r.m, r.w, r.mvp, r.mer], 16, UiKit.LIGHT_MUTE, UiKit.font_bold, 5)
	rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(rec)


## Botão grande de adesivo: título em Titan, linha de apoio e uma gota da cor de um time.
func _big(t: String, sub: String, cb: Callable, primary: bool, team: int, deg: float, size := 34) -> Control:
	var b := UiKit.button("", cb, primary)
	b.custom_minimum_size = Vector2(0, 104 if primary else (86 if size >= 30 else 78))
	if not primary:
		b.add_theme_stylebox_override("normal", UiKit.sb(UiKit.CARD, 16, 4, UiKit.LINE, 18))
		b.add_theme_stylebox_override("hover", UiKit.sb(Color("fff3c4"), 16, 4, UiKit.LINE, 18))
		b.add_theme_stylebox_override("focus", UiKit.sb(Color.TRANSPARENT, 18, 4, UiKit.ACCENT, 18))
	var row := UiKit.hbox(14)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -14
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var blob := Blob.new()
	blob.color = GameData.TEAMS[team].color
	blob.custom_minimum_size = Vector2(44, 44) if size >= 30 else Vector2(34, 34)
	blob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	blob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(blob)
	var v := UiKit.vbox(-2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var tl := UiKit.title(t, (size + 12) if primary else size)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	var sl := UiKit.label(sub, 16, UiKit.INK if primary else UiKit.MUTE, UiKit.font_bold)
	sl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sl)
	return UiKit.tilt(b, deg)


## Gota de tinta desenhada (ícone dos botões do início).
class Blob extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.36
		var ink := Color(0.07, 0.065, 0.09)
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			var w := 1.0 + 0.12 * sin(a * 5.0 + 1.3) + 0.06 * sin(a * 9.0)
			pts.append(c + Vector2(cos(a), sin(a)) * r * w)
		var outline := PackedVector2Array()
		for q in pts:
			outline.append(c + (q - c) * 1.0 + (q - c).normalized() * 3.0)
		draw_colored_polygon(outline, ink)
		draw_colored_polygon(pts, color)
		draw_circle(c + Vector2(r * 1.05, r * 0.85), r * 0.22 + 3.0, ink)
		draw_circle(c + Vector2(r * 1.05, r * 0.85), r * 0.22, color)
		draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.2, Color(1, 1, 1, 0.55))


func _solo() -> void:
	var s: Dictionary = Save.data.settings
	_header("Partida solo")
	content.add_child(UiKit.label("Você e mais 11 bots, com times sorteados.", 18, UiKit.MUTE))
	_section("Arena")
	var names := []
	for m in GameData.MAPS:
		names.append(m.name)
	names.append("Aleatória")
	var cur: int = s.map if s.map >= 0 else 3
	content.add_child(UiKit.choices(names, cur, func(i: int) -> void:
		Save.data.settings.map = i if i < 3 else -1
		Save.save_data()
		show_screen("solo")))
	content.add_child(UiKit.small(GameData.MAPS[s.map].desc if s.map >= 0 else "Uma das três arenas, sorteada a cada partida."))
	_section("Nível dos bots")
	var dn := []
	for d in GameData.DIFF:
		dn.append(d.n)
	content.add_child(UiKit.choices(dn, s.diff, func(i: int) -> void:
		Save.data.settings.diff = i
		Save.save_data()))
	_section("Duração")
	content.add_child(UiKit.choices(["2 min", "3 min", "4 min"], GameData.DURS.find(s.dur), func(i: int) -> void:
		Save.data.settings.dur = GameData.DURS[i]
		Save.save_data()))
	content.add_child(UiKit.spacer(4))
	var go := UiKit.button("Começar partida", func() -> void: start_solo.emit(), true, 26)
	go.custom_minimum_size.y = 66
	content.add_child(go)
	content.add_child(_back_row())


func _online() -> void:
	var s: Dictionary = Save.data.settings
	_header("Jogar online")
	content.add_child(UiKit.label("Uma pessoa cria a sala e os outros entram pelo endereço dela. As vagas que sobrarem ficam com bots.", 18, UiKit.MUTE))
	if Net.status != "":
		var st := UiKit.label(Net.status, 18, Color("17161c"), UiKit.font_bold)
		st.add_theme_stylebox_override("normal", UiKit.sb(UiKit.YELLOW, 12, 0, Color.TRANSPARENT, 14))
		content.add_child(st)
	_section("Criar uma sala")
	var hrow := UiKit.hbox(10)
	content.add_child(hrow)
	var port_e := LineEdit.new()
	port_e.text = str(s.port)
	port_e.placeholder_text = "Porta"
	port_e.custom_minimum_size = Vector2(130, 50)
	hrow.add_child(UiKit.label("Porta", 18, UiKit.MUTE))
	hrow.add_child(port_e)
	var host_cb := func() -> void:
		var port := int(port_e.text)
		if port < 1024 or port > 65535:
			Net.status = "A porta precisa ser um número entre 1024 e 65535."
			show_screen("online")
			return
		Save.data.settings.port = port
		Save.save_data()
		if Net.host(port) != OK:
			show_screen("online")
	var hb := UiKit.button("Criar sala", host_cb, true)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(hb)
	var ips := local_ips()
	if ips.size() > 0:
		content.add_child(UiKit.small("Endereços deste computador: %s. Pelo Radmin VPN, passe para os amigos o IP que aparece ao lado do seu nome na janela do Radmin (ele também está nesta lista)." % ", ".join(ips)))
	content.add_child(UiKit.small("Todos precisam estar na mesma versão do jogo (%s). Quem estiver com outra versão é recusado com aviso." % Net.game_version))
	_section("Entrar numa sala")
	var jrow := UiKit.hbox(10)
	content.add_child(jrow)
	var ip_e := LineEdit.new()
	ip_e.text = s.last_ip
	ip_e.placeholder_text = "Endereço (IP)"
	ip_e.custom_minimum_size = Vector2(240, 50)
	ip_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jrow.add_child(ip_e)
	var jport := LineEdit.new()
	jport.text = str(s.port)
	jport.custom_minimum_size = Vector2(110, 50)
	jrow.add_child(jport)
	var join_cb := func() -> void:
		var ip := ip_e.text.strip_edges()
		var port := int(jport.text)
		if ip == "" or port < 1024 or port > 65535:
			Net.status = "Confira o endereço e a porta (um número entre 1024 e 65535)."
			show_screen("online")
			return
		Save.data.settings.last_ip = ip
		Save.data.settings.port = port
		Save.save_data()
		Net.join(ip, port)
		show_screen("online")
	jrow.add_child(UiKit.button("Entrar", join_cb, true))
	ip_e.text_submitted.connect(func(_t: String) -> void: join_cb.call())
	content.add_child(_back_row())


static func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			out.append(a)
	return out


func _on_lobby() -> void:
	if screen in ["lobby", "online"]:
		show_screen("lobby")


func _on_session_ended(reason: String) -> void:
	if not is_inside_tree():
		return
	Net.status = reason
	show_screen("online" if screen in ["lobby", "online"] else "home", reason)


func _lobby() -> void:
	if not Net.online:
		show_screen("online")
		return
	var me := Net.my_id()
	_header("Sala")
	if multiplayer.is_server():
		var ips := local_ips()
		content.add_child(UiKit.label("Peça para seus amigos entrarem em %s, porta %d." % [(", ".join(ips) if ips.size() > 0 else "seu endereço"), Save.data.settings.port], 18, UiKit.MUTE))
	if not Net.players.has(me):
		content.add_child(UiKit.label(Net.status if Net.status != "" else "Entrando na sala…", 20))
		content.add_child(UiKit.button("Cancelar", func() -> void:
			Net.leave()
			show_screen("online")))
		return
	var cols := UiKit.hbox(12)
	content.add_child(cols)
	for k in 3:
		var c := UiKit.panel(14)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_stylebox_override("panel", UiKit.sb(UiKit.SOFT, 16, 2, GameData.TEAMS[k].color, 14))
		cols.add_child(c)
		var v := UiKit.vbox(6)
		c.add_child(v)
		v.add_child(UiKit.rich("[b]%s[/b]" % UiKit.team_bb(k, GameData.TEAMS[k].name), 22))
		var n := 0
		for id in Net.players:
			var pl: Dictionary = Net.players[id]
			if pl.team != k:
				continue
			n += 1
			var tag := ""
			if id == me:
				tag = " (você)"
			if id == Net.leader:
				tag += " · líder"
			v.add_child(UiKit.label("%s%s\n%s" % [pl.name, tag, GameData.WEAPONS[pl.load.w].name], 16))
		for i in Net.TEAM_SIZE - n:
			v.add_child(UiKit.label("vaga para bot", 16, UiKit.MUTE))
		if Net.players[me].team != k:
			var kk := k
			var jb := UiKit.button("Entrar neste time", func() -> void: Net.request_team(kk), false, 16)
			jb.disabled = n >= Net.TEAM_SIZE
			v.add_child(jb)
	var leader := Net.is_leader()
	_section("Regras da partida" + ("" if leader else " (o líder escolhe)"))
	var names := []
	for m in GameData.MAPS:
		names.append(m.name)
	names.append("Aleatória")
	var cmap: int = Net.cfg.map if Net.cfg.map >= 0 else 3
	var map_row := UiKit.choices(names, cmap, func(i: int) -> void:
		var c := Net.cfg.duplicate()
		c.map = i if i < 3 else -1
		Net.request_cfg(c))
	var dn := []
	for d in GameData.DIFF:
		dn.append("Bots " + d.n.to_lower())
	var diff_row := UiKit.choices(dn, Net.cfg.diff, func(i: int) -> void:
		var c := Net.cfg.duplicate()
		c.diff = i
		Net.request_cfg(c))
	var dur_row := UiKit.choices(["2 min", "3 min", "4 min"], GameData.DURS.find(int(Net.cfg.dur)), func(i: int) -> void:
		var c := Net.cfg.duplicate()
		c.dur = GameData.DURS[i]
		Net.request_cfg(c))
	for r in [map_row, diff_row, dur_row]:
		for b in r.get_children():
			b.disabled = not leader
		content.add_child(r)
	var row := UiKit.hbox(10)
	content.add_child(row)
	if leader:
		var go := UiKit.button("Começar partida", func() -> void: Net.request_start(), true, 24)
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
	else:
		var wait := UiKit.label("Esperando o líder começar…", 20, UiKit.MUTE)
		wait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(wait)
	row.add_child(UiKit.button("Sair da sala", func() -> void:
		Net.leave()
		show_screen("online")))
	content.add_child(UiKit.small("Trocou de visual ou de arma? Os outros veem quando você voltar para a sala."))


func _char() -> void:
	var p: Dictionary = Save.data.profile
	_header("Personagem")
	content.add_child(UiKit.label("Só muda a aparência. Cada escolha fica salva na hora.", 18, UiKit.MUTE))
	_section("Nome")
	var name_e := LineEdit.new()
	name_e.text = p.name
	name_e.max_length = 12
	name_e.custom_minimum_size = Vector2(320, 50)
	content.add_child(name_e)
	_name_err = UiKit.label("", 16, UiKit.BAD)
	_name_err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_err.visible = false
	content.add_child(_name_err)
	name_e.text_changed.connect(func(t: String) -> void:
		if Save.valid_name(t):
			_name_err.text = ""
			_name_err.visible = false
			Save.data.profile.name = t.strip_edges()
			Save.save_data()
			refresh_top()
			Net.update_my_info()
		else:
			_name_err.visible = true
			_name_err.text = "Use de 2 a 12 letras ou números. Seu último nome válido continua salvo." if t.strip_edges().length() < 2 or t.strip_edges().length() > 12 else "Use só letras, números, espaço, ponto, hífen ou sublinhado.")
	var opt := func(title_s: String, items: Array, key: String) -> void:
		_section(title_s)
		var names := []
		var cur := 0
		for i in items.size():
			names.append(items[i].n)
			if items[i].id == p[key]:
				cur = i
		var its := items
		content.add_child(UiKit.choices(names, cur, func(i: int) -> void: _set_prof(key, its[i].id)))
	var sw := func(title_s: String, colors: Array, key: String) -> void:
		_section(title_s)
		content.add_child(UiKit.swatches(colors, int(p[key]), func(i: int) -> void: _set_prof(key, i)))
	opt.call("Corpo", GameData.BODIES, "body")
	sw.call("Tom de pele", GameData.SKINS, "skin")
	opt.call("Cabelo", GameData.HAIRS, "hair")
	sw.call("Cor do cabelo", GameData.HAIRC, "hairc")
	opt.call("Roupa", GameData.OUTFITS, "outfit")
	sw.call("Cor da roupa", GameData.OUTC, "outc")
	opt.call("Acessório", GameData.ACCS, "acc")
	var row := UiKit.hbox(10)
	content.add_child(row)
	row.add_child(UiKit.button("Sortear visual", func() -> void:
		_hist.append(Save.data.profile.duplicate())
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var keep: String = Save.data.profile.name
		Save.data.profile.merge(GameData.random_app(rng), true)
		Save.data.profile.name = keep
		_after_prof()))
	var undo := UiKit.button("Desfazer", func() -> void:
		if _hist.size() > 0:
			Save.data.profile = _hist.pop_back()
			_after_prof())
	undo.disabled = _hist.is_empty()
	row.add_child(undo)
	row.add_child(UiKit.button("Restaurar padrão", func() -> void:
		_hist.append(Save.data.profile.duplicate())
		var keep: String = Save.data.profile.name
		Save.data.profile = Save.DEFAULTS.profile.duplicate()
		Save.data.profile.name = keep
		_after_prof()))
	content.add_child(_back_row())


func _set_prof(key: String, v) -> void:
	if Save.data.profile[key] == v:
		return
	_hist.append(Save.data.profile.duplicate())
	Save.data.profile[key] = v
	_after_prof()


func _after_prof() -> void:
	Save.save_data()
	Net.update_my_info()
	show_screen("char")


func _arsenal() -> void:
	var L: Dictionary = Save.data.load
	_header("Arsenal")
	content.add_child(UiKit.label("Todas as 10 armas já vêm liberadas. As teclas 1 a 0 trocam rápido.", 18, UiKit.MUTE))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	var group := ButtonGroup.new()
	for i in GameData.WEAPONS.size():
		var w: Dictionary = GameData.WEAPONS[i]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == L.w
		b.text = "%d  %s\n%s" % [(i + 1) % 10, w.name, GameData.ROLES[w.role]]
		b.custom_minimum_size = Vector2(150, 78)
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func() -> void:
			Sfx.play("click", -10.0)
			Save.data.load.w = idx
			Save.save_data()
			Net.update_my_info()
			show_screen("arsenal"))
		grid.add_child(b)
	var w2: Dictionary = GameData.WEAPONS[L.w]
	var head := UiKit.hbox(12)
	content.add_child(head)
	var hv := UiKit.vbox(2)
	head.add_child(hv)
	hv.add_child(UiKit.small(GameData.ROLES[w2.role]))
	hv.add_child(UiKit.title(w2.name, 38))
	content.add_child(UiKit.label(w2.desc, 18))
	var stars: Dictionary = GameData.weapon_stars(L.w, L.mod)
	for item in [["Alcance", "alc"], ["Poder", "pow"], ["Cobertura", "cov"], ["Mobilidade", "mob"], ["Economia de tinta", "eco"]]:
		var r := UiKit.hbox(12)
		var nl := UiKit.label(item[0], 17)
		nl.custom_minimum_size = Vector2(190, 0)
		r.add_child(nl)
		var sb := StatBar.new()
		sb.value = stars.st[item[1]]
		sb.change = stars.ch.get(item[1], 0)
		sb.custom_minimum_size = Vector2(300, 16)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(sb)
		content.add_child(r)
	var fair := UiKit.label("Toda arma soma 16 pontos de atributo. Se ganha alcance, perde em outra coisa.", 16, UiKit.MUTE)
	fair.add_theme_stylebox_override("normal", UiKit.sb(UiKit.SOFT, 12, 0, Color.TRANSPARENT, 12))
	content.add_child(fair)
	_section("Ajuste da arma")
	var mods := []
	for m in GameData.MODS:
		mods.append(m.n)
	content.add_child(UiKit.choices(mods, L.mod, func(i: int) -> void:
		Save.data.load.mod = i
		Save.save_data()
		Net.update_my_info()
		show_screen("arsenal"), 150))
	content.add_child(UiKit.small(GameData.MODS[L.mod].d))
	_section("Acabamento (só visual)")
	var fc := []
	var fnames := []
	for f in GameData.FINISHES:
		fc.append(f.c)
		fnames.append(f.n)
	content.add_child(UiKit.swatches(fc, L.fin, func(i: int) -> void:
		Save.data.load.fin = i
		Save.save_data()
		Net.update_my_info()
		show_screen("arsenal"), fnames))
	_section("Tanque de tinta")
	var trow := UiKit.hbox(8)
	content.add_child(trow)
	var lv: int = GameData.level_info(Save.data.xp).l
	var tg := ButtonGroup.new()
	for t in GameData.TANKS:
		var ok: bool = t.unlock <= lv
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = tg
		b.button_pressed = t.lv == L.tank
		b.disabled = not ok
		b.text = "Nível %d\n%d de tinta\n%s" % [t.lv, t.cap, ("sem peso" if t.mul >= 1.0 else "−%d%% veloc." % roundi((1.0 - t.mul) * 100)) if ok else "libera no nível %d" % t.unlock]
		b.tooltip_text = "" if ok else "Suba para o nível %d para liberar." % t.unlock
		b.custom_minimum_size = Vector2(0, 96)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 15)
		var lvn: int = t.lv
		b.pressed.connect(func() -> void:
			Save.data.load.tank = lvn
			Save.save_data()
			Net.update_my_info()
			show_screen("arsenal"))
		trow.add_child(b)
	content.add_child(UiKit.small("Tanques maiores levam mais tinta, mas pesam: você anda um pouco mais devagar. Novos tanques liberam ao subir de nível."))
	content.add_child(_back_row())


class StatBar extends Control:
	var value := 3
	var change := 0

	func _draw() -> void:
		var n := 6
		var gap := 4.0
		var w := (size.x - gap * (n - 1)) / n
		for i in n:
			var r := Rect2(i * (w + gap), 0, w, size.y)
			var c := UiKit.SOFT
			if i < value:
				c = UiKit.INK
			if change > 0 and i == value - 1:
				c = UiKit.OK
			draw_style_box(UiKit.sb(c, 4, 0, Color.TRANSPARENT, 0), r)
			if change < 0 and i == value:
				draw_style_box(UiKit.sb(Color.TRANSPARENT, 4, 2, UiKit.BAD, 0), r)


func _options() -> void:
	var s: Dictionary = Save.data.settings
	_header("Opções")
	var save_apply := func() -> void:
		Save.apply_settings()
		Save.save_data()
	var add_slider := func(t: String, minv: float, maxv: float, step: float, key: String, fmt: String) -> void:
		var row := UiKit.hbox(14)
		var l := UiKit.label("%s: %s" % [t, fmt % s[key]], 18)
		l.custom_minimum_size = Vector2(320, 0)
		row.add_child(l)
		var sl := UiKit.slider(minv, maxv, step, s[key], func(x: float) -> void:
			s[key] = x
			l.text = "%s: %s" % [t, fmt % x]
			save_apply.call())
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sl)
		content.add_child(row)
	var add_toggle := func(t: String, key: String, note: String) -> void:
		var cb := CheckButton.new()
		cb.text = t
		cb.button_pressed = bool(s[key])
		cb.add_theme_font_size_override("font_size", 19)
		cb.toggled.connect(func(v: bool) -> void:
			s[key] = v
			save_apply.call())
		content.add_child(cb)
		if note != "":
			content.add_child(UiKit.small(note))
	_section("Controles")
	add_slider.call("Sensibilidade do mouse", 0.2, 3.0, 0.1, "sens", "%.1f×")
	add_toggle.call("Inverter eixo vertical", "invert_y", "")
	add_slider.call("Campo de visão", 60.0, 95.0, 1.0, "fov", "%d°")
	_section("Som e tela")
	add_slider.call("Volume", 0.0, 1.0, 0.05, "volume", "%.2f")
	add_toggle.call("Tela cheia", "fullscreen", "")
	_section("Qualidade gráfica")
	content.add_child(UiKit.choices(["Baixa", "Média", "Alta"], s.quality, func(i: int) -> void:
		s.quality = i
		save_apply.call()))
	content.add_child(UiKit.small("Baixa desliga sombras. Alta liga sombras, oclusão de ambiente e brilho. Vale a partir da próxima partida."))
	_section("Jogadores")
	add_toggle.call("Mostrar nomes sobre os jogadores", "names", "")
	_section("Acessibilidade")
	add_toggle.call("Efeitos e tremor de câmera", "fx", "Respingos voando e câmera tremendo ao levar tinta.")
	add_toggle.call("Texturas por time", "tex", "Listras na tinta da Brasa e bolinhas na do Mangue. Ajuda quem tem daltonismo. Vale a partir da próxima partida.")
	_section("Discord")
	add_toggle.call("Mostrar no Discord o que estou jogando", "discord", "Aparece no seu perfil: menu, sala, partida ou resultado, com mapa, time e número de jogadores. Nunca vai IP, nome de outros jogadores nem dados da sua conta. Precisa do Discord aberto no computador.")
	var row := UiKit.hbox(10)
	content.add_child(row)
	row.add_child(UiKit.button("Restaurar opções padrão", func() -> void:
		Save.reset_settings()
		show_screen("options")))
	row.add_child(UiKit.button("Apagar meu progresso", _confirm_wipe))
	content.add_child(_back_row())


func _confirm_wipe() -> void:
	UiKit.clear(content)
	content.add_child(UiKit.title("Apagar seu progresso?", 40))
	content.add_child(UiKit.label("Isso zera seu nível, a experiência e os tanques liberados, e volta personagem e armas ao padrão. Não dá para desfazer.", 18, UiKit.MUTE))
	var row := UiKit.hbox(10)
	content.add_child(row)
	row.add_child(UiKit.button("Cancelar", func() -> void: show_screen("options"), true))
	row.add_child(UiKit.button("Apagar tudo", func() -> void:
		Save.wipe()
		show_screen("home", "Progresso apagado.")))
	_focus_first()


func _help() -> void:
	_header("Como jogar")
	var parts := [
		["Objetivo", "Três times de quatro. Quando o relógio zera, ganha o time com mais chão pintado. Durante a partida não aparece porcentagem: os ícones do time que está na frente crescem, e quem ficou muito para trás recebe o aviso de perigo."],
		["Teclado e mouse", "W A S D anda. O mouse mira. Clique esquerdo atira, Q ou botão direito joga a bomba. Shift: nadar na tinta do seu time. Espaço pula. Segure Tab para ver o mapa. Esc pausa."],
		["Controle", "Analógico esquerdo anda e o direito mira. RT atira, RB joga a bomba, LT nada, A pula. Start pausa."],
		["Nadar e subir", "Segure Shift: você vira uma gota de tinta. Na sua cor, nada bem mais rápido, enche o tanque depressa e some da vista dos outros times (em movimento, só deixa ondinhas). Fora da sua cor, a gota fica lenta e à mostra. Nadando contra uma parede pintada da sua cor, você sobe por ela."],
		["Tinta", "O tanque nas costas mostra quanto resta. Ele enche quando você para de atirar: em cima da sua cor, três vezes mais rápido, e deslizando nela, mais ainda. A bomba gasta quase metade do tanque."],
		["Respingado", "Levou tinta demais, volta para a base em 4 segundos sem perder nada. Ninguém de outro time passa pela barreira da sua base."],
		["Fim da partida", "Aí sim aparece a porcentagem de cada time. MVP é quem mais somou pintura, respingos e assistências. O destaque por mérito vai para quem mais ajudou o time e nunca é o mesmo jogador do MVP."],
		["Jogo justo", "Os mapas são iguais para os três times. Cada arma soma 16 pontos de atributo, tanques maiores pesam mais e os times recebem a mesma mistura de funções."],
	]
	for p in parts:
		var pnl := UiKit.panel(16)
		pnl.add_theme_stylebox_override("panel", UiKit.sb(UiKit.SOFT, 16, 0, Color.TRANSPARENT, 16))
		var v := UiKit.vbox(4)
		pnl.add_child(v)
		v.add_child(UiKit.title(p[0], 28))
		v.add_child(UiKit.label(p[1], 17))
		content.add_child(pnl)
	content.add_child(_back_row())
