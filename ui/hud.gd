class_name Hud
extends CanvasLayer
## Interface da partida.
## Topo: relógio e os jogadores de cada time (ativo ou respingado). Durante a partida não há porcentagem:
## os ícones do time que está na frente ficam maiores e o time muito atrás recebe o aviso de perigo.
## A porcentagem só aparece no resultado. Tinta: arco ao lado da mira (e o tanque nas costas).
## Tab abre o mapa da partida; Esc pausa.

const LEAD_GAP := 0.03     # diferença mínima (fração do mapa) para um time aparecer na frente
const DANGER_GAP := 0.10   # a partir desta diferença para o líder, o time recebe "Perigo!"

var game = null
var root: Control
var timer_l: Label
var timer_pill: PanelContainer
var groups: Array = []      # TeamIcons por time, na ordem: o seu primeiro
var mm: TextureRect
var mm_mat: ShaderMaterial
var mm_dots: MapDots
var map_p: Control
var feed_box: VBoxContainer
var xh: Crosshair
var arc: InkArc
var wcard: PanelContainer
var wname_l: Label
var bomb_dot: BombDot
var big_l: Label
var toast_l: Label
var dead_box: VBoxContainer
var dead_l: RichTextLabel
var dead_t: Label
var hint_l: Label
var vig: ColorRect
var vig_mat: ShaderMaterial
var click_p: PanelContainer
var pause_p: Control
var paused := false
var _big_t := 0.0
var _toast_t := 0.0
var _vig := 0.0
var _swallow := false
var _hint_t := 14.0
var _feed: Array = []


## Ícone de um jogador: adesivo redondo com o símbolo do time.
static func draw_player_icon(ci: CanvasItem, c: Vector2, r: float, team: int, alive: bool, me: bool) -> void:
	var tc: Color = GameData.TEAMS[team].color
	var ink := Color(0.07, 0.065, 0.09)
	ci.draw_circle(c, r + 3.0, ink)
	ci.draw_circle(c, r, tc if alive else Color(0.42, 0.41, 0.45))
	if me:
		ci.draw_arc(c, r + 5.5, 0.0, TAU, 28, Color.WHITE, 2.5, true)
	var s := r * 0.52
	var gc := ink if alive else Color(0.25, 0.24, 0.28)
	match team:
		0:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.95, s * 0.7), c + Vector2(-s * 0.95, s * 0.7)]), gc)
		1:
			ci.draw_rect(Rect2(c - Vector2(s, s) * 0.78, Vector2(s, s) * 1.56), gc)
		_:
			ci.draw_circle(c, s * 0.85, gc)
	if not alive:
		ci.draw_line(c + Vector2(-r, -r) * 0.6, c + Vector2(r, r) * 0.6, ink, 4.0, true)
		ci.draw_line(c + Vector2(r, -r) * 0.6, c + Vector2(-r, r) * 0.6, ink, 4.0, true)


class TeamIcons extends Control:
	var game = null
	var team := 0
	var scale_now := 1.0
	var scale_want := 1.0
	var danger := false

	func _draw() -> void:
		if game == null:
			return
		var ps := []
		for pid in game.players:
			if game.players[pid].team == team:
				ps.append(game.players[pid])
		ps.sort_custom(func(a, b): return a.pid < b.pid)
		var r := 15.0 * scale_now
		var step := r * 2.0 + 9.0
		var x0 := size.x * 0.5 - step * (ps.size() - 1) * 0.5
		for i in ps.size():
			var p: Player = ps[i]
			Hud.draw_player_icon(self, Vector2(x0 + i * step, size.y * 0.5 + 6.0), r, team, p.alive, p == game.me)
		if danger and int(Time.get_ticks_msec() / 300) % 2 == 0:
			var f: Font = UiKit.font_title
			var txt := "PERIGO!"
			var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var pos := Vector2(size.x * 0.5 - w * 0.5, 12.0)
			draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.05, 0.04, 0.06))
			draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.ACCENT)


## Mancha de tinta escura atrás do relógio, com borda na cor do time.
class TimerSplat extends Control:
	var color := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var rx := size.x * 0.5
		var ry := size.y * 0.5
		var ink := Color(0.07, 0.065, 0.09, 0.92)
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 40:
			var a := TAU * i / 40.0
			var w := 1.0 + 0.07 * sin(a * 5.0 + 0.8) + 0.04 * sin(a * 9.0 + 2.1)
			var d := Vector2(cos(a) * rx, sin(a) * ry) * w
			outer.append(c + d * 1.0 + d.normalized() * 4.0)
			inner.append(c + d * 0.94)
		draw_colored_polygon(outer, color)
		draw_colored_polygon(inner, ink)
		for q in [Vector2(rx * 1.08, ry * 0.55), Vector2(-rx * 1.1, -ry * 0.35), Vector2(rx * 0.6, ry * 1.12)]:
			draw_circle(c + q, 5.0, color)


class InkArc extends Control:
	var frac := 1.0
	var bomb := 0.45
	var color := Color.WHITE
	var alpha := 1.0

	func _draw() -> void:
		if alpha <= 0.01:
			return
		var c := size * 0.5
		var r := 34.0
		var a0 := -PI * 0.38
		var a1 := PI * 0.38
		var bg := Color(0.05, 0.04, 0.07, 0.6 * alpha)
		draw_arc(c, r, a0, a1, 32, bg, 9.0, true)
		var low := frac < bomb
		var col := Color(color, alpha)
		if frac < 0.2 and int(Time.get_ticks_msec() / 200) % 2 == 0:
			col = Color(UiKit.BAD, alpha)
		var af := a1 - (a1 - a0) * clampf(frac, 0.0, 1.0)
		if frac > 0.01:
			draw_arc(c, r, a1, af, 32, col, 6.0, true)
		# marca do custo da bomba
		var ab := a1 - (a1 - a0) * bomb
		var d := Vector2(cos(ab), sin(ab))
		draw_line(c + d * (r - 7.0), c + d * (r + 7.0), Color(1, 1, 1, alpha) if not low else Color(UiKit.BAD, alpha), 2.5, true)


class Crosshair extends Control:
	var hit := 0.0
	var charge := 0.0
	var color := Color.WHITE

	func _draw() -> void:
		var c := size / 2.0
		draw_arc(c, 11.0, 0.0, TAU, 32, Color(0, 0, 0, 0.55), 5.0, true)
		draw_arc(c, 11.0, 0.0, TAU, 32, color, 2.5, true)
		draw_circle(c, 2.2, Color.WHITE)
		if charge > 0.0:
			draw_arc(c, 18.0, -PI / 2.0, -PI / 2.0 + TAU * charge, 32, Color.WHITE if charge < 0.99 else color, 3.0, true)
		if hit > 0.0:
			for a in [0.785, 2.356, 3.927, 5.498]:
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * 15.0, c + d * 23.0, Color.WHITE, 3.0, true)


class BombDot extends Control:
	var is_ready := true
	var color := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 13.0, Color(0.05, 0.04, 0.07))
		draw_circle(c, 10.0, color if is_ready else Color(0.35, 0.34, 0.38))
		draw_rect(Rect2(c + Vector2(-3, -15), Vector2(6, 5)), Color(0.05, 0.04, 0.07))


## Pontos dos colegas no mapa da partida.
class MapDots extends Control:
	var game = null
	var rot := 0.0

	func _draw() -> void:
		if game == null or game.me == null:
			return
		var me: Player = game.me
		var half: float = game.paint.half
		for pid in game.players:
			var p: Player = game.players[pid]
			if not p.alive or p.team != me.team:
				continue
			var w := Vector2(p.global_position.x, p.global_position.z) / (2.0 * half)
			var pos := (w.rotated(-rot) + Vector2(0.5, 0.5)) * size
			Hud.draw_player_icon(self, pos, 9.0, p.team, true, p == me)


func setup(g) -> void:
	game = g
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	UiKit.fonts()
	var me: Player = game.me
	var tc: Color = GameData.TEAMS[me.team].color

	vig = ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig_mat = ShaderMaterial.new()
	vig_mat.shader = load("res://shaders/vignette.gdshader")
	vig.material = vig_mat
	root.add_child(vig)

	xh = Crosshair.new()
	_center(xh, Vector2(60, 60))
	xh.color = tc
	arc = InkArc.new()
	_center(arc, Vector2(100, 100))
	arc.color = tc
	arc.bomb = GameData.BOMB.cost_pct

	# topo: relógio e os quatro jogadores de cada time
	var top := UiKit.vbox(2)
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.custom_minimum_size = Vector2(700, 0)
	top.position = Vector2(-350, 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	timer_pill = PanelContainer.new()
	timer_pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var splat_bg := TimerSplat.new()
	splat_bg.color = tc
	splat_bg.show_behind_parent = true
	splat_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splat_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	timer_pill.add_child(splat_bg)
	timer_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	timer_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(timer_pill)
	timer_l = UiKit.outlined("3:00", 44, UiKit.LIGHT, null, 0)
	timer_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_l.custom_minimum_size = Vector2(170, 70)
	timer_pill.add_child(timer_l)
	var row := UiKit.hbox(26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
	var order := [me.team]
	for k in 3:
		if k != me.team:
			order.append(k)
	for k in order:
		var ti := TeamIcons.new()
		ti.game = game
		ti.team = k
		ti.custom_minimum_size = Vector2(170, 52)
		ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ti)
		groups.append(ti)

	feed_box = UiKit.vbox(6)
	feed_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	feed_box.position = Vector2(-380, 18)
	feed_box.custom_minimum_size = Vector2(360, 0)
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed_box)

	# canto de baixo: arma e bomba
	wcard = UiKit.dark_panel(12)
	wcard.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wcard.position = Vector2(-300, -84)
	wcard.custom_minimum_size = Vector2(280, 0)
	wcard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wcard)
	var wr := UiKit.hbox(12)
	wcard.add_child(wr)
	bomb_dot = BombDot.new()
	bomb_dot.custom_minimum_size = Vector2(34, 34)
	bomb_dot.color = tc
	wr.add_child(bomb_dot)
	var wv := UiKit.vbox(0)
	wr.add_child(wv)
	wname_l = UiKit.label(me.w.name, 20, UiKit.LIGHT, UiKit.font_title)
	wv.add_child(wname_l)
	wv.add_child(UiKit.label("Tanque %d" % me.tank_lv, 15, UiKit.LIGHT_MUTE, UiKit.font_bold))

	big_l = UiKit.outlined("", 96, UiKit.LIGHT, null, 22)
	big_l.set_anchors_preset(Control.PRESET_CENTER)
	big_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big_l.custom_minimum_size = Vector2(1200, 120)
	big_l.position = Vector2(-600, -230)
	big_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(big_l)

	toast_l = UiKit.label("", 20, UiKit.INK, UiKit.font_bold)
	toast_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_l.position = Vector2(-300, 170)
	toast_l.custom_minimum_size = Vector2(600, 0)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_l.add_theme_stylebox_override("normal", UiKit.sb(UiKit.CARD, 12, 3, UiKit.LINE, 14))
	toast_l.visible = false
	root.add_child(toast_l)

	dead_box = UiKit.vbox(4)
	dead_box.set_anchors_preset(Control.PRESET_CENTER)
	dead_box.position = Vector2(-260, 60)
	dead_box.custom_minimum_size = Vector2(520, 0)
	dead_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dead_box.visible = false
	root.add_child(dead_box)
	dead_l = UiKit.rich("", 24)
	dead_l.add_theme_color_override("default_color", UiKit.LIGHT)
	dead_l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	dead_l.add_theme_constant_override("outline_size", 8)
	dead_box.add_child(dead_l)
	dead_t = UiKit.outlined("", 64)
	dead_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dead_box.add_child(dead_t)

	hint_l = UiKit.outlined("Clique atira · Q bomba · Shift nada na sua tinta e sobe parede pintada · Espaço pula · Tab mapa · Esc pausa", 18, UiKit.LIGHT, UiKit.font_bold, 6)
	hint_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_l.position = Vector2(-600, -48)
	hint_l.custom_minimum_size = Vector2(1200, 0)
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint_l)

	_build_map()
	click_p = _center_card("Clique para jogar", "O mouse fica preso na janela. Esc solta.")
	root.add_child(click_p)
	_build_pause()
	capture_mouse()


func _center(c: Control, s: Vector2) -> void:
	c.custom_minimum_size = s
	c.size = s
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.position = -s / 2.0
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)


func _center_card(t: String, sub: String) -> PanelContainer:
	var p := UiKit.panel(20)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(460, 0)
	p.position = Vector2(-230, 120)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UiKit.vbox(4)
	p.add_child(v)
	var a := UiKit.title(t, 32)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := UiKit.small(sub)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	p.visible = false
	return p


## Mapa da partida (Tab): planta do mapa com a tinta e os colegas; a sua base fica embaixo.
func _build_map() -> void:
	map_p = ColorRect.new()
	(map_p as ColorRect).color = Color(0.03, 0.03, 0.05, 0.55)
	map_p.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_p.visible = false
	root.add_child(map_p)
	mm = TextureRect.new()
	mm.texture = game.paint.map_bg
	mm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mm.custom_minimum_size = Vector2(620, 620)
	mm.size = Vector2(620, 620)
	mm.set_anchors_preset(Control.PRESET_CENTER)
	mm.position = Vector2(-310, -290)
	mm_mat = ShaderMaterial.new()
	mm_mat.shader = load("res://shaders/minimap.gdshader")
	mm_mat.set_shader_parameter("paint_tex", game.paint.tex)
	mm_mat.set_shader_parameter("bg_tex", game.paint.map_bg)
	mm_mat.set_shader_parameter("round_mask", false)
	for k in 3:
		mm_mat.set_shader_parameter(["team_a", "team_b", "team_c"][k], GameData.TEAMS[k].color)
	# a base do jogador fica embaixo do mapa
	var a: float = GameData.base_ang(game.me.team)
	var rot := a - PI / 2.0
	mm_mat.set_shader_parameter("rot", rot)
	mm.material = mm_mat
	mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_p.add_child(mm)
	mm_dots = MapDots.new()
	mm_dots.game = game
	mm_dots.rot = rot
	mm_dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	mm_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm.add_child(mm_dots)
	var cap := UiKit.outlined("Mapa", 34)
	cap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cap.position = Vector2(-60, 24)
	map_p.add_child(cap)


func _build_pause() -> void:
	pause_p = ColorRect.new()
	(pause_p as ColorRect).color = Color(0.02, 0.02, 0.04, 0.7)
	pause_p.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_p.visible = false
	root.add_child(pause_p)
	var box := UiKit.panel(26)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 0)
	box.position = Vector2(-260, -230)
	pause_p.add_child(box)
	var v := UiKit.vbox(14)
	box.add_child(v)
	v.add_child(UiKit.title("Pausa" if not game.online else "Menu", 46))
	if game.online:
		v.add_child(UiKit.small("A partida segue para os outros."))
	v.add_child(UiKit.label("Sensibilidade do mouse", 18, UiKit.MUTE, UiKit.font_bold))
	var set_sens := func(x: float) -> void:
		Save.data.settings.sens = x
		Save.save_data()
	v.add_child(UiKit.slider(0.2, 3.0, 0.1, Save.data.settings.sens, set_sens))
	v.add_child(UiKit.label("Volume", 18, UiKit.MUTE, UiKit.font_bold))
	var set_vol := func(x: float) -> void:
		Save.data.settings.volume = x
		Save.apply_settings()
		Save.save_data()
	v.add_child(UiKit.slider(0.0, 1.0, 0.05, Save.data.settings.volume, set_vol))
	var row := UiKit.hbox(10)
	v.add_child(row)
	var resume := func() -> void:
		set_paused(false)
	var cont := UiKit.button("Voltar ao jogo", resume, true)
	cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cont)
	var quit := UiKit.button("Sair", _confirm_quit)
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(quit)
	pause_p.set_meta("first", cont)


func _confirm_quit() -> void:
	var box := UiKit.panel(26)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(480, 0)
	box.position = Vector2(-240, -110)
	var v := UiKit.vbox(14)
	box.add_child(v)
	v.add_child(UiKit.title("Sair da partida?", 38))
	v.add_child(UiKit.label("Você não ganha experiência desta partida.", 18, UiKit.MUTE))
	var row := UiKit.hbox(10)
	v.add_child(row)
	var stay_cb := func() -> void:
		box.queue_free()
		set_paused(false)
	var stay := UiKit.button("Ficar", stay_cb, true)
	row.add_child(stay)
	var quit_cb := func() -> void:
		get_tree().paused = false
		var main := get_tree().current_scene
		if main and main.has_method("quit_match"):
			main.quit_match()
	row.add_child(UiKit.button("Sair", quit_cb))
	pause_p.add_child(box)
	stay.grab_focus()


# ---------------- entradas ----------------

func blocks_input() -> bool:
	return paused or _swallow


func capture_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func release_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_paused(v: bool) -> void:
	paused = v
	pause_p.visible = v
	if not game.online:
		get_tree().paused = v
	if v:
		release_mouse()
		var first: Button = pause_p.get_meta("first")
		first.grab_focus()
	else:
		for c in pause_p.get_children():
			if c is PanelContainer and c.get_index() > 0:
				c.queue_free()
		capture_mouse()
		_swallow = true


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause"):
		if game.phase != "end":
			set_paused(not paused)
		get_viewport().set_input_as_handled()
		return
	if paused:
		return
	if e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		capture_mouse()
		_swallow = true
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game and not paused and game.phase == "play" and not game.online:
		set_paused(true)


# ---------------- mensagens ----------------

func big(t: String, c: Color, dur: float) -> void:
	big_l.text = t
	big_l.add_theme_color_override("font_color", c)
	big_l.visible = true
	_big_t = dur
	# entra grande e meio torto e assenta, como um carimbo
	big_l.pivot_offset = big_l.size * 0.5
	big_l.scale = Vector2(1.7, 1.7)
	big_l.rotation = deg_to_rad(-6.0)
	big_l.modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(big_l, "scale", Vector2.ONE, 0.28)
	tw.tween_property(big_l, "rotation", deg_to_rad(-2.0), 0.28)
	tw.tween_property(big_l, "modulate:a", 1.0, 0.12)


func toast(t: String) -> void:
	toast_l.text = t
	toast_l.visible = true
	_toast_t = 2.4


func feed(bb: String) -> void:
	var r := UiKit.rich(bb, 17)
	r.add_theme_color_override("default_color", UiKit.LIGHT)
	r.add_theme_stylebox_override("normal", UiKit.sb(Color(0.08, 0.075, 0.1, 0.82), 10, 2, Color(0, 0, 0), 10))
	r.custom_minimum_size = Vector2(360, 0)
	feed_box.add_child(r)
	_feed.append({"n": r, "t": 4.0})
	while _feed.size() > 3:
		_feed[0].n.queue_free()
		_feed.remove_at(0)


func hurt_flash(c: Color) -> void:
	vig_mat.set_shader_parameter("tint", c)
	_vig = 0.85


func hitmark() -> void:
	xh.hit = 0.15


# ---------------- atualização ----------------

func _process(delta: float) -> void:
	if game == null or game.me == null:
		return
	var me: Player = game.me
	if _swallow and not Input.is_action_pressed("fire"):
		_swallow = false
	_big_t -= delta
	big_l.visible = _big_t > 0.0
	_toast_t -= delta
	toast_l.visible = _toast_t > 0.0
	_vig = maxf(0.0, _vig - delta * 1.6)
	var hurt := (1.0 - clampf(me.hp / 100.0, 0.0, 1.0)) * 0.6 if me.alive else 0.0
	vig_mat.set_shader_parameter("amount", maxf(_vig, hurt))
	xh.hit = maxf(0.0, xh.hit - delta)
	xh.charge = me.charge if me.charging else 0.0
	var show_aim: bool = me.alive and not paused and game.phase != "end" and not me.sliding
	xh.visible = show_aim
	xh.queue_redraw()
	arc.frac = me.ink / me.cap
	var want_a := 1.0 if (arc.frac < 0.98 or game.t - me.last_fire < 1.0) and me.alive and not paused else 0.0
	arc.alpha = move_toward(arc.alpha, want_a, delta * 4.0)
	arc.queue_redraw()
	bomb_dot.is_ready = me.ink >= me.cap * GameData.BOMB.cost_pct
	bomb_dot.queue_redraw()
	var shown_left: float = game.dur if game.phase in ["wait", "count"] else game.left
	var s := ceili(shown_left)
	timer_l.text = "%d:%02d" % [s / 60, s % 60]
	timer_l.add_theme_color_override("font_color", UiKit.ACCENT if game.phase == "play" and game.left <= 30.0 else UiKit.LIGHT)
	_update_teams(delta)
	if not me.alive and game.phase == "play":
		dead_box.visible = true
		var k = game.players.get(me.killer_id)
		dead_l.text = "[center]Respingado por [b]%s[/b][/center]" % UiKit.team_bb(k.team, k.pname) if k else "[center]Respingado[/center]"
		var tl: float = GameData.RESPAWN_TIME - (game.t - me.ko_t)
		dead_t.text = str(ceili(tl)) if tl > 0.0 else ""
	else:
		dead_box.visible = false
	click_p.visible = not paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless" and game.phase != "end" and Input.get_connected_joypads().is_empty()
	_hint_t -= delta
	hint_l.modulate.a = clampf(_hint_t / 2.0, 0.0, 1.0) if game.phase == "play" else 1.0
	map_p.visible = Input.is_action_pressed("scoreboard") and not paused
	if map_p.visible:
		mm_dots.queue_redraw()
	for i in range(_feed.size() - 1, -1, -1):
		_feed[i].t -= delta
		if _feed[i].t <= 0.0:
			_feed[i].n.queue_free()
			_feed.remove_at(i)


## Pista de quem lidera, sem número: ícones maiores para o líder e "Perigo!" para quem ficou muito atrás.
func _update_teams(delta: float) -> void:
	var counts: Array = game.paint.counts
	var total := maxf(1.0, float(game.paint.total))
	var best := 0
	for k in 3:
		if counts[k] > counts[best]:
			best = k
	var second := 0.0
	for k in 3:
		if k != best:
			second = maxf(second, counts[k] / total)
	var leading: bool = game.phase == "play" and counts[best] / total - second >= LEAD_GAP
	for g in groups:
		var ti: TeamIcons = g
		ti.scale_want = 1.0 if (leading and ti.team == best) else (0.8 if leading else 0.9)
		ti.danger = game.phase == "play" and (counts[best] - counts[ti.team]) / total >= DANGER_GAP
		ti.scale_now = move_toward(ti.scale_now, ti.scale_want, delta * 1.5)
		ti.queue_redraw()
