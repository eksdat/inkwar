class_name PaintLayer
extends Node
## Guarda a tinta do mapa:
## - uma grade de 25 cm (dono de cada pedaço do chão e dos topos; usada para pontuar e para a velocidade);
## - uma imagem de 2048x2048 (um byte por ponto: 0 sem tinta, 1 a 3 = time) que o shader do chão e o mapa desenham;
## - um atlas de paredes (5 cm por ponto) para as laterais dos blocos, usado para escalar; parede não pontua.
## Em mapas com alturas, cada respingo só pinta a superfície na altura em que bateu (o chão ao lado
## de um contêiner não recebe a tinta que caiu em cima dele, e vice-versa).
## Todos os computadores aplicam a mesma lista de respingos, enviada pelo servidor.

const IMG := 2048
const CELL := 0.25
const WALL_PX := 0.05
const WALL_W := 2048
const WALL_H := 1024

var half := 20.0
var gn := 160
var img: Image
var tex: ImageTexture
var surf_img: Image
var surf_tex: ImageTexture
var _surf := PackedByteArray()
var own := PackedByteArray()
var flag := PackedByteArray()   # 0 livre, 1 fora da arena, 2 base, 3 não pinta
var cell_sid := PackedByteArray()
var counts := [0, 0, 0]
var total := 0
var geo: ArenaGeo
var faces: Array = []          # paredes: {b, n, t, w, h, x0, y0, base}
var face_of := {}              # "bloco:lado" -> índice em faces
var wall_img: Image
var wall_tex: ImageTexture
var _wall := PackedByteArray()
var _dirty := false
var _wall_dirty := false
var _upd := 0.0
var _px := 1.0                 # metros por ponto da imagem do chão


func setup(g: ArenaGeo) -> void:
	geo = g
	half = g.half
	gn = int(ceil(2.0 * half / CELL))
	_px = 2.0 * half / IMG
	img = Image.create_empty(IMG, IMG, false, Image.FORMAT_R8)
	tex = ImageTexture.create_from_image(img)
	surf_img = Image.create_empty(IMG, IMG, false, Image.FORMAT_R8)
	for b in g.blocks:
		_raster_block(b)
	_surf = surf_img.get_data()
	surf_tex = ImageTexture.create_from_image(surf_img)
	own.resize(gn * gn)
	flag.resize(gn * gn)
	cell_sid.resize(gn * gn)
	own.fill(0)
	flag.fill(0)
	counts = [0, 0, 0]
	total = 0
	for gz in gn:
		for gx in gn:
			var x := -half + (gx + 0.5) * CELL
			var z := -half + (gz + 0.5) * CELL
			var i := gz * gn + gx
			var sid := _sid_at(x, z)
			cell_sid[i] = sid
			if not g.inside(x, z):
				flag[i] = 1
				continue
			if g.shape != "level" and g.obstacle_at(x, z) >= 0:
				flag[i] = 3
				continue
			if sid > 0 and g.blocks[sid - 1].kind == "metal":
				flag[i] = 3
				continue
			var pk := g.pad_at(x, z)
			if pk >= 0:
				flag[i] = 2
				own[i] = pk + 1
				counts[pk] += 1
			total += 1
	_setup_walls()
	_make_map_bg()


## Planta do mapa para o mapa da partida: chão cinza, topos mais claros conforme a altura.
var map_bg: ImageTexture

func _make_map_bg() -> void:
	var bi := Image.create_empty(gn, gn, false, Image.FORMAT_RGBA8)
	for gz in gn:
		for gx in gn:
			var i := gz * gn + gx
			var f := flag[i]
			if f == 1:
				bi.set_pixel(gx, gz, Color(0, 0, 0, 0))
				continue
			var x := -half + (gx + 0.5) * CELL
			var z := -half + (gz + 0.5) * CELL
			var h := surface_height(x, z)
			var v := 0.36 + clampf(h / 3.4, 0.0, 1.0) * 0.36
			var c := Color(v, v, v * 1.06, 1.0)
			if f == 3:
				c = Color(0.16, 0.16, 0.19, 1.0)
			bi.set_pixel(gx, gz, c)
	map_bg = ImageTexture.create_from_image(bi)


## Preenche na imagem de superfícies o contorno do topo do bloco (id = índice + 1).
func _raster_block(b: Dictionary) -> void:
	var c: Vector2 = b.c
	var ax: Vector2 = b.ax * b.hu
	var ay: Vector2 = b.ay * b.hv
	var pts := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
	var ppx := []
	for p in pts:
		ppx.append((p + Vector2(half, half)) / _px)
	var y0 := IMG
	var y1 := 0
	for p in ppx:
		y0 = mini(y0, int(floor(p.y)))
		y1 = maxi(y1, int(ceil(p.y)))
	y0 = clampi(y0, 0, IMG - 1)
	y1 = clampi(y1, 0, IMG - 1)
	var col := Color(float(b.id) / 255.0, 0, 0)
	for py in range(y0, y1 + 1):
		var yy := py + 0.5
		var xa := INF
		var xb := -INF
		for i in 4:
			var p0: Vector2 = ppx[i]
			var p1: Vector2 = ppx[(i + 1) % 4]
			if (p0.y <= yy and p1.y > yy) or (p1.y <= yy and p0.y > yy):
				var x := p0.x + (yy - p0.y) * (p1.x - p0.x) / (p1.y - p0.y)
				xa = minf(xa, x)
				xb = maxf(xb, x)
		if xb >= xa:
			var ia := clampi(int(round(xa)), 0, IMG - 1)
			var ib := clampi(int(round(xb)) - 1, 0, IMG - 1)
			if ib >= ia:
				surf_img.fill_rect(Rect2i(ia, py, ib - ia + 1, 1), col)


func _sid_at(x: float, z: float) -> int:
	var px := int((x + half) / _px)
	var py := int((z + half) / _px)
	if px < 0 or py < 0 or px >= IMG or py >= IMG:
		return 0
	return _surf[py * IMG + px]


func _gi(x: float, z: float) -> int:
	var gx := int(floor((x + half) / CELL))
	var gz := int(floor((z + half) / CELL))
	if gx < 0 or gz < 0 or gx >= gn or gz >= gn:
		return -1
	return gz * gn + gx


func owner_at(x: float, z: float) -> int:
	var i := _gi(x, z)
	return 0 if i < 0 else own[i]


func cell_flag(x: float, z: float) -> int:
	var i := _gi(x, z)
	return 1 if i < 0 else flag[i]


func surface_height(x: float, z: float) -> float:
	return geo.surface_height(x, z) if geo.shape == "level" else 0.0


## A superfície sid aceita um respingo que bateu na altura y?
func _accepts(sid: int, y: float) -> bool:
	if sid == 0:
		return y < 0.6
	var b: Dictionary = geo.blocks[sid - 1]
	if b.ramp != "":
		return y > -0.4 and y < b.h + 0.6
	return absf(y - b.h) < 0.55


## Pinta um círculo. y = altura onde bateu (NAN = a superfície do centro do círculo).
## Devolve (quadrados pintados, quadrados tomados de outro time).
func stamp(x: float, z: float, r: float, team: int, y := NAN) -> Vector2i:
	var painted := 0
	var taken := 0
	var tv := team + 1
	var level := geo.shape == "level"
	if level and is_nan(y):
		y = surface_height(x, z)
	var ok := {}
	var r2 := r * r
	var x0 := maxi(0, int(floor((x - r + half) / CELL)))
	var x1 := mini(gn - 1, int(floor((x + r + half) / CELL)))
	var z0 := maxi(0, int(floor((z - r + half) / CELL)))
	var z1 := mini(gn - 1, int(floor((z + r + half) / CELL)))
	for gz in range(z0, z1 + 1):
		var dz := -half + (gz + 0.5) * CELL - z
		for gx in range(x0, x1 + 1):
			var dx := -half + (gx + 0.5) * CELL - x
			if dx * dx + dz * dz > r2:
				continue
			var i := gz * gn + gx
			if flag[i] != 0:
				continue
			if level:
				var sid: int = cell_sid[i]
				if not ok.has(sid):
					ok[sid] = _accepts(sid, y)
				if not ok[sid]:
					continue
			var o := own[i]
			if o == tv:
				continue
			if o > 0:
				counts[o - 1] -= 1
				taken += 1
			own[i] = tv
			counts[team] += 1
			painted += 1
	_draw_circle(x, z, r, tv, y, ok)
	return Vector2i(painted, taken)


func _draw_circle(x: float, z: float, r: float, tv: int, y: float, ok: Dictionary) -> void:
	var cx := (x + half) / _px
	var cy := (z + half) / _px
	var rp := maxf(1.0, r / _px)
	var col := Color(float(tv) / 255.0, 0, 0)
	var py0 := maxi(0, int(cy - rp))
	var py1 := mini(IMG - 1, int(cy + rp))
	var level := geo.shape == "level"
	for py in range(py0, py1 + 1):
		var dy := py + 0.5 - cy
		var hw := rp * rp - dy * dy
		if hw <= 0.0:
			continue
		hw = sqrt(hw)
		var xa := maxi(0, int(cx - hw))
		var xb := mini(IMG - 1, int(cx + hw))
		if xb < xa:
			continue
		if not level:
			img.fill_rect(Rect2i(xa, py, xb - xa + 1, 1), col)
			continue
		# corta o trecho nas bordas das superfícies que não estão na altura do respingo
		var row := py * IMG
		var run := -1
		for px in range(xa, xb + 1):
			var sid: int = _surf[row + px]
			if not ok.has(sid):
				ok[sid] = _accepts(sid, y)
			if ok[sid]:
				if run < 0:
					run = px
			elif run >= 0:
				img.fill_rect(Rect2i(run, py, px - run, 1), col)
				run = -1
		if run >= 0:
			img.fill_rect(Rect2i(run, py, xb - run + 1, 1), col)
	_dirty = true


func percent(team: int) -> float:
	return 100.0 * counts[team] / maxf(1.0, total)


# ---------------- paredes ----------------

## Cada lateral de bloco que pode ser pintada ganha um retângulo no atlas.
func _setup_walls() -> void:
	faces.clear()
	face_of.clear()
	wall_img = Image.create_empty(WALL_W, WALL_H, false, Image.FORMAT_R8)
	var sx := 0
	var sy := 0
	var shelf := 0
	for bi in geo.blocks.size():
		var b: Dictionary = geo.blocks[bi]
		if b.ramp != "" or b.h < 0.5 or b.kind in ["metal", "base"]:
			continue
		for side in 4:
			var n: Vector2
			var t: Vector2
			var w: float
			match side:
				0:
					n = b.ax
					t = b.ay
					w = 2.0 * b.hv
				1:
					n = -b.ax
					t = -b.ay
					w = 2.0 * b.hv
				2:
					n = b.ay
					t = -b.ax
					w = 2.0 * b.hu
				_:
					n = -b.ay
					t = b.ax
					w = 2.0 * b.hu
			var pw := int(ceil(w / WALL_PX)) + 2
			var ph := int(ceil(b.h / WALL_PX)) + 2
			if sx + pw > WALL_W:
				sx = 0
				sy += shelf
				shelf = 0
			if sy + ph > WALL_H:
				push_warning("Atlas de paredes cheio; algumas laterais não vão pintar.")
				break
			var dist: float = b.hu if side < 2 else b.hv
			var center: Vector2 = (b.c as Vector2) + n * dist
			faces.append({"b": bi, "n": n, "t": t, "w": w, "h": b.h, "x0": sx + 1, "y0": sy + 1, "c": center})
			face_of["%d:%d" % [bi, side]] = faces.size() - 1
			sx += pw
			shelf = maxi(shelf, ph)
	_wall = wall_img.get_data()
	wall_tex = ImageTexture.create_from_image(wall_img)


## Lado do bloco atingido, pela normal da colisão. -1 = lateral que não pinta.
func face_for_hit(block_index: int, normal: Vector3) -> int:
	if block_index < 0 or block_index >= geo.blocks.size():
		return -1
	var b: Dictionary = geo.blocks[block_index]
	var n2 := Vector2(normal.x, normal.z)
	var best := -1
	var bd := 0.6
	for side in 4:
		var d: Vector2 = b.ax if side == 0 else (-b.ax if side == 1 else (b.ay if side == 2 else -b.ay))
		var dt := d.dot(n2)
		if dt > bd:
			bd = dt
			best = side
	if best < 0:
		return -1
	return face_of.get("%d:%d" % [block_index, best], -1)


## Coordenadas (s ao longo da parede, a partir do meio; y de baixo para cima) de um ponto na parede.
func face_coords(fi: int, p: Vector3) -> Vector2:
	var f: Dictionary = faces[fi]
	var rel := Vector2(p.x, p.z) - (f.c as Vector2)
	return Vector2(rel.dot(f.t), p.y)


func wall_owner(fi: int, s: float, y: float) -> int:
	if fi < 0:
		return 0
	var f: Dictionary = faces[fi]
	var px := int(f.x0 + (s + f.w * 0.5) / WALL_PX)
	var py := int(f.y0 + (f.h - y) / WALL_PX)
	if px < f.x0 or py < f.y0 or px >= f.x0 + int(f.w / WALL_PX) or py >= f.y0 + int(f.h / WALL_PX):
		return 0
	return _wall[py * WALL_W + px]


func wall_stamp(fi: int, s: float, y: float, r: float, team: int) -> void:
	if fi < 0 or fi >= faces.size():
		return
	var f: Dictionary = faces[fi]
	var cx: float = f.x0 + (s + f.w * 0.5) / WALL_PX
	var cy: float = f.y0 + (f.h - y) / WALL_PX
	var rp := maxf(1.0, r / WALL_PX)
	var xmin: int = f.x0
	var xmax: int = f.x0 + int(f.w / WALL_PX) - 1
	var ymin: int = f.y0
	var ymax: int = f.y0 + int(f.h / WALL_PX) - 1
	var v := team + 1
	var col := Color(float(v) / 255.0, 0, 0)
	if rp >= 4.0:
		# mancha grande: borda ondulada, como tinta de verdade (a forma depende só da posição,
		# então sai igual em todas as máquinas)
		var ph := fmod(s * 13.7 + y * 7.3, TAU)
		var rmax := rp * 1.3
		for py in range(maxi(ymin, int(cy - rmax)), mini(ymax, int(cy + rmax)) + 1):
			var dy2 := py + 0.5 - cy
			for px in range(maxi(xmin, int(cx - rmax)), mini(xmax, int(cx + rmax)) + 1):
				var dx2 := px + 0.5 - cx
				var a := atan2(dy2, dx2)
				var rr := rp * (1.0 + 0.16 * sin(a * 5.0 + ph) + 0.09 * sin(a * 9.0 + ph * 1.7) + 0.05 * sin(a * 14.0 + ph * 0.6))
				if dx2 * dx2 + dy2 * dy2 <= rr * rr:
					wall_img.set_pixel(px, py, col)
					_wall[py * WALL_W + px] = v
		_wall_dirty = true
		return
	for py in range(maxi(ymin, int(cy - rp)), mini(ymax, int(cy + rp)) + 1):
		var dy := py + 0.5 - cy
		var hw := rp * rp - dy * dy
		if hw <= 0.0:
			continue
		hw = sqrt(hw)
		var xa := maxi(xmin, int(cx - hw))
		var xb := mini(xmax, int(cx + hw))
		if xb < xa:
			continue
		wall_img.fill_rect(Rect2i(xa, py, xb - xa + 1, 1), col)
		for px in range(xa, xb + 1):
			_wall[py * WALL_W + px] = v
	_wall_dirty = true


## Quatro cantos da parede no atlas (para as UVs da malha): u0, v0, u1, v1 em 0..1.
func face_uv_rect(fi: int) -> Rect2:
	var f: Dictionary = faces[fi]
	return Rect2(float(f.x0) / WALL_W, float(f.y0) / WALL_H, f.w / WALL_PX / WALL_W, f.h / WALL_PX / WALL_H)


func _process(delta: float) -> void:
	_upd -= delta
	if _upd <= 0.0 and (_dirty or _wall_dirty):
		if _dirty:
			tex.update(img)
		if _wall_dirty:
			wall_tex.update(wall_img)
		_dirty = false
		_wall_dirty = false
		_upd = 1.0 / 20.0
