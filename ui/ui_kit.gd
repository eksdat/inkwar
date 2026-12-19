class_name UiKit
extends RefCounted
## Tema visual e atalhos para montar telas por código.
## Identidade de rua de Porto Matiz: fundo de asfalto, cartões de papel de cartaz com contorno de tinta preta,
## botões como adesivos, títulos em Titan One. Amarelo é a cor de destaque da interface (nenhum time usa amarelo).

const BG := Color("15141a")        # asfalto (fundo das telas)
const CARD := Color("f4efe4")      # papel de cartaz
const SOFT := Color("e6dfd0")      # papel mais escuro (campos, trilhos)
const LINE := Color("17161c")      # contorno de tinta
const INK := Color("17161c")       # texto em cima do papel
const MUTE := Color("6b6576")      # texto secundário em cima do papel
const LIGHT := Color("f4efe4")     # texto em cima do asfalto
const LIGHT_MUTE := Color("b9b3c4")
const ACCENT := Color("ffd23f")
const ORANGE := ACCENT             # compatibilidade: botão principal
const YELLOW := ACCENT
const OK := Color("2f9e5f")
const BAD := Color("d9363e")

static var _theme: Theme
static var font_body: Font
static var font_bold: Font
static var font_title: Font


static func fonts() -> void:
	if font_body:
		return
	font_body = _load_font("res://fonts/Nunito-Bold.woff2")
	font_bold = _load_font("res://fonts/Nunito-ExtraBold.woff2")
	font_title = _load_font("res://fonts/TitanOne-Regular.woff2")


static func _load_font(path: String) -> Font:
	var f = load(path)
	if f is FontFile:
		var ff: FontFile = f
		var fb: Array[Font] = [ThemeDB.fallback_font]
		ff.fallbacks = fb
		return ff
	return ThemeDB.fallback_font


static func sb(c: Color, radius := 14, border := 0, bc := Color.TRANSPARENT, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = bc
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	fonts()
	var t := Theme.new()
	t.default_font = font_body
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", CARD)
	t.set_color("font_hover_pressed_color", "Button", CARD)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.4))
	t.set_font("font", "Button", font_bold)
	t.set_stylebox("normal", "Button", sb(Color("fffaf0"), 14, 3, LINE, 16))
	t.set_stylebox("hover", "Button", sb(Color("fff3c4"), 14, 3, LINE, 16))
	t.set_stylebox("pressed", "Button", sb(INK, 14, 3, LINE, 16))
	t.set_stylebox("hover_pressed", "Button", sb(INK, 14, 3, ACCENT, 16))
	t.set_stylebox("focus", "Button", sb(Color.TRANSPARENT, 16, 4, ACCENT, 16))
	t.set_stylebox("disabled", "Button", sb(SOFT, 14, 3, Color(LINE, 0.3), 16))
	t.set_stylebox("panel", "PanelContainer", sb(CARD, 20, 4, LINE, 22))
	t.set_stylebox("panel", "Panel", sb(CARD, 20, 4, LINE, 22))
	t.set_stylebox("normal", "LineEdit", sb(Color("fffaf0"), 12, 3, LINE, 14))
	t.set_stylebox("focus", "LineEdit", sb(Color("fffaf0"), 12, 3, ACCENT, 14))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_font("font", "LineEdit", font_bold)
	t.set_stylebox("slider", "HSlider", sb(SOFT, 6, 2, LINE, 4))
	t.set_stylebox("grabber_area", "HSlider", sb(ACCENT, 6, 2, LINE, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(ACCENT.lightened(0.15), 6, 2, LINE, 4))
	t.set_stylebox("background", "ProgressBar", sb(SOFT, 6, 2, LINE, 0))
	t.set_stylebox("fill", "ProgressBar", sb(ACCENT, 6, 2, LINE, 0))
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("bold_font", "RichTextLabel", font_bold)
	t.set_font("normal_font", "RichTextLabel", font_body)
	t.set_stylebox("panel", "TooltipPanel", sb(CARD, 8, 2, LINE, 8))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("scroll", "VScrollBar", sb(Color.TRANSPARENT, 4, 0, Color.TRANSPARENT, 2))
	t.set_stylebox("grabber", "VScrollBar", sb(Color(LINE, 0.5), 4, 0, Color.TRANSPARENT, 2))
	t.set_stylebox("grabber_highlight", "VScrollBar", sb(LINE, 4, 0, Color.TRANSPARENT, 2))
	_theme = t
	return t


static func label(text: String, size := 20, color := INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text.length() > 28 else TextServer.AUTOWRAP_OFF
	return l


static func title(text: String, size := 52, color := INK) -> Label:
	fonts()
	var l := label(text, size, color, font_title)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


static func small(text: String) -> Label:
	return label(text, 16, MUTE)


static func rich(bbcode: String, size := 18) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bbcode
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, cb := Callable(), primary := false, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_size_override("font_size", size)
	if primary:
		b.add_theme_stylebox_override("normal", sb(ACCENT, 16, 4, LINE, 22))
		b.add_theme_stylebox_override("hover", sb(ACCENT.lightened(0.18), 16, 4, LINE, 22))
		b.add_theme_stylebox_override("pressed", sb(INK, 16, 4, LINE, 22))
		b.add_theme_stylebox_override("disabled", sb(SOFT, 16, 4, Color(LINE, 0.3), 22))
		b.add_theme_stylebox_override("focus", sb(Color.TRANSPARENT, 18, 4, CARD, 22))
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", INK)
		b.add_theme_color_override("font_pressed_color", ACCENT)
		b.add_theme_font_override("font", font_title if font_title else font_bold)
	if cb.is_valid():
		var on_press := func() -> void:
			Sfx.play("click", -8.0)
			cb.call()
		b.pressed.connect(on_press)
	return b


static func panel(pad := 22) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(CARD, 20, 4, LINE, pad))
	return p


## Painel escuro e translúcido para usar por cima do jogo.
static func dark_panel(pad := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(Color(0.08, 0.075, 0.1, 0.82), 16, 3, Color(0, 0, 0, 0.9), pad))
	return p


## Texto com contorno grosso, legível em cima de qualquer cena (HUD).
static func outlined(text: String, size := 24, color := LIGHT, font: Font = null, outline := 10) -> Label:
	fonts()
	var l := label(text, size, color, font if font else font_title)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06, 0.95))
	l.add_theme_constant_override("outline_size", outline)
	return l


## Inclina levemente um controle, como um adesivo colado à mão.
## Containers zeram a rotação dos filhos, então o controle vai dentro de um suporte simples
## que copia o tamanho mínimo e as regras de expansão dele.
static func tilt(c: Control, deg := -2.0) -> Control:
	var holder := Control.new()
	holder.size_flags_horizontal = c.size_flags_horizontal
	holder.size_flags_vertical = c.size_flags_vertical
	holder.size_flags_stretch_ratio = c.size_flags_stretch_ratio
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.rotation = deg_to_rad(deg)
	var sync := func() -> void:
		holder.custom_minimum_size = c.get_combined_minimum_size()
	c.minimum_size_changed.connect(sync)
	sync.call()
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	return holder


static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func flow(sep := 8) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", sep)
	h.add_theme_constant_override("v_separation", sep)
	return h


## Fileira de opções em que só uma fica marcada.
static func choices(opts: Array, current: int, cb: Callable, min_w := 0.0) -> HFlowContainer:
	var row := flow(8)
	var group := ButtonGroup.new()
	for i in opts.size():
		var b := Button.new()
		b.text = str(opts[i])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(min_w, 46)
		b.add_theme_font_size_override("font_size", 18)
		var idx := i
		var on_press := func() -> void:
			Sfx.play("click", -10.0)
			cb.call(idx)
		b.pressed.connect(on_press)
		row.add_child(b)
	return row


## Bolinhas de cor (pele, cabelo, roupa, acabamento).
static func swatches(colors: Array, current: int, cb: Callable, names: Array = []) -> HFlowContainer:
	var row := flow(10)
	var group := ButtonGroup.new()
	for i in colors.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = names[i] if i < names.size() else "Cor %d" % (i + 1)
		var c: Color = colors[i]
		b.add_theme_stylebox_override("normal", sb(c, 23, 3, LINE, 0))
		b.add_theme_stylebox_override("hover", sb(c, 23, 4, LINE, 0))
		b.add_theme_stylebox_override("pressed", sb(c, 23, 5, ACCENT, 0))
		b.add_theme_stylebox_override("hover_pressed", sb(c, 23, 5, ACCENT, 0))
		b.add_theme_stylebox_override("focus", sb(Color.TRANSPARENT, 23, 4, ACCENT, 0))
		var idx := i
		var on_press := func() -> void:
			Sfx.play("click", -10.0)
			cb.call(idx)
		b.pressed.connect(on_press)
		row.add_child(b)
	return row


static func slider(minv: float, maxv: float, step: float, value: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(240, 32)
	s.value_changed.connect(cb)
	return s


static func spacer(h := 8) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func team_bb(k: int, text: String) -> String:
	return "[color=#%s]%s %s[/color]" % [GameData.team_hex(k), GameData.TEAMS[k].sym, text]
