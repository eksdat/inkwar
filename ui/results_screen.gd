class_name ResultsScreen
extends Control
## Tela de resultado: time vencedor, MVP, indicado por mérito, experiência e placar.

signal done

var res := {}


func setup(r: Dictionary) -> void:
	res = r
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/menu_bg.gdshader")
	for k in 3:
		bm.set_shader_parameter(["team_a", "team_b", "team_c"][k], GameData.TEAMS[k].color)
	bm.set_shader_parameter("base", UiKit.BG)
	bm.set_shader_parameter("accent", UiKit.ACCENT)
	bg.material = bm
	bg.resized.connect(func() -> void: bm.set_shader_parameter("res", bg.size))
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var outer := MarginContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 34 if side != "top" else 24)
	scroll.add_child(outer)
	var col := UiKit.vbox(18)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(col)

	var counts: Array = r.counts
	var total: float = maxf(1.0, float(r.total))
	var order := [0, 1, 2]
	order.sort_custom(func(a, b): return counts[a] > counts[b])
	var top: int = counts[order[0]]
	var winners := []
	for k in order:
		if counts[k] == top:
			winners.append(k)
	var place := func(k: int) -> int:
		for i in 3:
			if counts[order[i]] == counts[k]:
				return i
		return 2
	var me_id := multiplayer.get_unique_id()
	var my_row = null
	for row in r.rows:
		if int(row.pid) == me_id:
			my_row = row
	var my_team: int = my_row.team if my_row else 0
	var my_place: int = place.call(my_team)

	# cabeçalho: quem venceu e, só agora, a porcentagem de cada time
	var t: String = "Empate!" if winners.size() > 1 else "Vitória %s %s %s" % [GameData.TEAMS[winners[0]].de, GameData.TEAMS[winners[0]].name, GameData.TEAMS[winners[0]].sym]
	var tc: Color = UiKit.LIGHT if winners.size() > 1 else GameData.TEAMS[winners[0]].color
	var tl := UiKit.outlined(t, 66, tc, null, 16)
	col.add_child(UiKit.tilt(tl, -2.0))
	if my_row:
		var where := "Seu time ficou em %dº lugar na %s." % [my_place + 1, GameData.MAPS[int(r.map)].name]
		col.add_child(UiKit.outlined(where, 21, UiKit.LIGHT, UiKit.font_bold, 7))
	var meter := InkMeter.new()
	meter.counts = counts
	meter.total = total
	meter.order = order
	meter.custom_minimum_size = Vector2(0, 62)
	col.add_child(meter)
	# legenda: um adesivo por time, do 1º ao 3º, com a porcentagem do mapa pintada
	var legend := UiKit.hbox(12)
	col.add_child(legend)
	for k in order:
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", UiKit.sb(GameData.TEAMS[k].color, 12, 4, UiKit.LINE, 16))
		tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pct := ("%.1f" % (100.0 * counts[k] / total)).replace(".", ",")
		var lt := UiKit.outlined("%dº  %s %s  %s%%" % [place.call(k) + 1, GameData.TEAMS[k].sym, GameData.TEAMS[k].name, pct], 26, UiKit.LIGHT, null, 9)
		lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_child(lt)
		legend.add_child(tag)
	var bv := col

	var awards := UiKit.hbox(16)
	bv.add_child(awards)
	var rows_by := {}
	for row in r.rows:
		rows_by[int(row.pid)] = row
	var mvp: Dictionary = rows_by[int(r.mvp)]
	var mer: Dictionary = rows_by[int(r.mer)]
	awards.add_child(_award(mvp, "MVP", "%d p pintados, %d respingo%s, %d assistência%s" % [mvp.paint, mvp.spl, "" if mvp.spl == 1 else "s", mvp.ast, "" if mvp.ast == 1 else "s"], me_id))
	var parts := []
	for it in [[mer.ast * 90, "%d assistência%s" % [mer.ast, "" if mer.ast == 1 else "s"]], [mer["def"] * 120, "%d defesa%s de aliados" % [mer["def"], "" if mer["def"] == 1 else "s"]], [mer.rec * 0.6, "%d p reconquistado%s dos outros times" % [mer.rec, "" if mer.rec == 1 else "s"]]]:
		if it[0] > 0:
			parts.append(it)
	parts.sort_custom(func(a, b): return a[0] > b[0])
	var why := []
	for it in parts:
		why.append(it[1])
	awards.add_child(_award(mer, "Indicado por mérito", ("%s." % ", ".join(why)) if why.size() > 0 else "Pintou sem parar para o time.", me_id))

	# experiência (só para quem jogou)
	if my_row:
		var xp_names := {"match": "Partida completa", "paint": "Sua pintura", "mvp": "MVP", "merit": "Indicado por mérito"}
		var place_names := ["1º lugar do time", "2º lugar do time", "3º lugar do time"]
		var xp_l := []
		for it in Scoring.xp_breakdown(float(my_row.paint), my_place, int(r.mvp) == me_id, int(r.mer) == me_id):
			xp_l.append([place_names[my_place] if it[0] == "place" else xp_names[it[0]], it[1]])
		var gain := 0
		for it in xp_l:
			gain += int(it[1])
		var before: Dictionary = GameData.level_info(Save.data.xp)
		var before_t := GameData.unlocked_tanks(Save.data.xp)
		Save.data.xp += gain
		Save.data.rec.m += 1
		if my_place == 0:
			Save.data.rec.w += 1
		if int(r.mvp) == me_id:
			Save.data.rec.mvp += 1
		if int(r.mer) == me_id:
			Save.data.rec.mer += 1
		Save.save_data()
		var after: Dictionary = GameData.level_info(Save.data.xp)
		var after_t := GameData.unlocked_tanks(Save.data.xp)
		var xpbox := UiKit.panel(20)
		bv.add_child(xpbox)
		var xr := UiKit.hbox(30)
		xpbox.add_child(xr)
		var xl := UiKit.vbox(6)
		xl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xr.add_child(xl)
		xl.add_child(UiKit.label("Experiência ganha", 17, UiKit.MUTE, UiKit.font_bold))
		for it in xp_l:
			var lr := UiKit.hbox(8)
			var a := UiKit.label(it[0], 18)
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lr.add_child(a)
			lr.add_child(UiKit.label("+%d" % it[1], 18))
			xl.add_child(lr)
		var tot := UiKit.hbox(8)
		var ta := UiKit.title("Total", 26)
		ta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tot.add_child(ta)
		tot.add_child(UiKit.title("+%d XP" % gain, 26))
		xl.add_child(tot)
		var xv := UiKit.vbox(8)
		xv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xr.add_child(xv)
		xv.add_child(UiKit.label("Seu nível", 17, UiKit.MUTE, UiKit.font_bold))
		var lvr := UiKit.hbox(10)
		lvr.add_child(UiKit.title("Nível %d" % after.l, 40))
		if after.l > before.l:
			lvr.add_child(UiKit.label("subiu!", 20, UiKit.OK, UiKit.font_bold))
		xv.add_child(lvr)
		var pb2 := ProgressBar.new()
		pb2.show_percentage = false
		pb2.max_value = after.need
		pb2.value = after.into
		pb2.custom_minimum_size = Vector2(0, 14)
		xv.add_child(pb2)
		xv.add_child(UiKit.small("%d / %d XP para o nível %d" % [after.into, after.need, after.l + 1]))
		for i in range(before_t, after_t):
			var tk: Dictionary = GameData.TANKS[i]
			var u := UiKit.label("Tanque %d liberado: %d de tinta, %d%% mais lento. Troque no Arsenal." % [tk.lv, tk.cap, roundi((1.0 - tk.mul) * 100)], 17, UiKit.INK, UiKit.font_bold)
			u.add_theme_stylebox_override("normal", UiKit.sb(UiKit.ACCENT, 10, 3, UiKit.LINE, 12))
			xv.add_child(u)

	var btns := UiKit.hbox(12)
	bv.add_child(btns)
	var cont := UiKit.button("Voltar para a sala" if Net.online else "Continuar", func() -> void: done.emit(), true, 24)
	cont.custom_minimum_size = Vector2(320, 60)
	btns.add_child(cont)
	cont.call_deferred("grab_focus")

	var board := UiKit.panel(20)
	bv.add_child(board)
	var bvv := UiKit.vbox(10)
	board.add_child(bvv)
	bvv.add_child(UiKit.title("Placar", 34))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	bvv.add_child(grid)
	for h in ["Jogador", "Equipe", "Pintura", "Respingos", "Assist.", "Defesas", "Pontos"]:
		grid.add_child(UiKit.label(h, 15, UiKit.MUTE, UiKit.font_bold))
	var rows: Array = r.rows.duplicate()
	rows.sort_custom(func(a, b):
		var pa: int = place.call(int(a.team))
		var pb3: int = place.call(int(b.team))
		if pa != pb3:
			return pa < pb3
		if a.team != b.team:
			return a.team < b.team
		return a.mvp > b.mvp)
	for row in rows:
		var mine: bool = int(row.pid) == me_id
		var tag := ""
		if int(row.pid) == int(r.mvp):
			tag += ", MVP"
		if int(row.pid) == int(r.mer):
			tag += ", mérito"
		var c := UiKit.INK if mine else Color("3c3846")
		var f := UiKit.font_bold if mine else null
		grid.add_child(UiKit.label("%s%s%s" % [row.name, " (você)" if mine else "", tag], 17, c, f))
		grid.add_child(UiKit.rich(UiKit.team_bb(int(row.team), GameData.TEAMS[int(row.team)].name), 17))
		for key in ["paint", "spl", "ast", "def", "mvp"]:
			var v: float = row[key]
			grid.add_child(UiKit.label(("%d p" % v) if key == "paint" else "%d" % roundi(v), 17, c, f))
	if my_place == 0 and my_row:
		Sfx.play("win")


func _award(row: Dictionary, tag: String, why: String, me_id: int) -> Control:
	var p := UiKit.panel(16)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UiKit.hbox(16)
	p.add_child(h)
	var por := Portrait3D.new(Vector2i(200, 240), true)
	por.auto_spin = false
	por.angle = -0.35
	por.custom_minimum_size = Vector2(170, 204)
	por.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(por)
	por.set_char(row.app, int(row.team), int(row.fin), int(row.w))
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var tg := UiKit.label(tag, 16, UiKit.INK, UiKit.font_bold)
	tg.add_theme_stylebox_override("normal", UiKit.sb(UiKit.ACCENT, 8, 3, UiKit.LINE, 10))
	tg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tg.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.add_child(tg)
	v.add_child(UiKit.title("%s%s" % [row.name, " (você)" if int(row.pid) == me_id else ""], 34))
	v.add_child(UiKit.rich("%s, %s" % [UiKit.team_bb(int(row.team), GameData.TEAMS[int(row.team)].name), GameData.WEAPONS[int(row.w)].name], 17))
	v.add_child(UiKit.label(why, 16, UiKit.MUTE))
	return p


## Barra de tinta do resultado: os três times lado a lado, do tamanho da área que pintaram.
## A parte do chão que ninguém pintou fica cinza. Os números ficam na legenda abaixo.
class InkMeter extends Control:
	var counts: Array = [0, 0, 0]
	var total := 1.0
	var order: Array = [0, 1, 2]

	func _draw() -> void:
		var ink := Color(0.07, 0.065, 0.09)
		var bar := Rect2(Vector2.ZERO, size)
		draw_style_box(UiKit.sb(Color(0.25, 0.24, 0.28), 14, 4, ink, 0), bar)
		var x := 4.0
		var w_all := bar.size.x - 8.0
		for k in order:
			var w := w_all * float(counts[k]) / total
			if w < 1.0:
				continue
			var r := Rect2(Vector2(x, 4.0), Vector2(w, bar.size.y - 8.0))
			draw_style_box(UiKit.sb(GameData.TEAMS[k].color, 10, 0, Color.TRANSPARENT, 0), r)
			draw_rect(Rect2(r.position + Vector2(6, 5), Vector2(maxf(0.0, w - 12.0), 6)), Color(1, 1, 1, 0.3))
			x += w
