class_name ArenaGeo
extends RefCounted
## Geometria de uma arena: formato do chão, obstáculos e bases.
## Tudo em metros, no plano XZ, com o centro da arena na origem.

var m: Dictionary
var shape := "circle"
var obs: Array = []       # {x, z, s, center}
var pads: Array = []      # {x, z, s, k}
var circles: Array = []   # para o formato "lobes"
var apothem := 0.0
var blocks: Array = []    # formato "level": {c, ax, ay, hu, hv, h, kind, ramp, id}
var outline := PackedVector2Array()
var half := 20.0          # metade do lado do quadrado coberto pela tinta
const PAD_R := 1.75
const PAD_R_LEVEL := 3.8
const _HEX_N := [Vector2(1.0, 0.0), Vector2(0.5, 0.8660254), Vector2(-0.5, 0.8660254)]


func _init(map_def: Dictionary) -> void:
	m = map_def
	shape = m.shape
	if shape == "level":
		_init_level()
		return
	for o in m.center:
		if o.r == 0.0:
			obs.append({"x": 0.0, "z": 0.0, "s": o.s, "center": true})
		else:
			for k in 3:
				_put(o, k)
	for o in m.sector:
		for k in 3:
			_put(o, k)
	for k in 3:
		var a := GameData.base_ang(k)
		pads.append({"x": cos(a) * m.spawn_r, "z": sin(a) * m.spawn_r, "s": PAD_R, "k": k})
	if shape == "hex":
		apothem = m.R * cos(PI / 6.0)
	elif shape == "lobes":
		circles.append({"x": 0.0, "z": 0.0, "r": m.R})
		for k in 3:
			var a := GameData.base_ang(k)
			circles.append({"x": cos(a) * m.lobe_d, "z": sin(a) * m.lobe_d, "r": m.lobe_r})


## Script do traçado do mapa (LevelOrla, LevelPraca ou LevelJardim).
var level_script = null


func _init_level() -> void:
	var lv = {"orla": LevelOrla, "praca": LevelPraca, "jardim": LevelJardim}.get(String(m.get("level", "orla")), LevelOrla)
	level_script = lv
	var sb: Array = lv.sector_blocks()
	for k in 3:
		var a := GameData.base_ang(k)
		var d := Vector2(cos(a), sin(a))
		var t := Vector2(-sin(a), cos(a))
		for b in sb:
			var u0: float = b[0]
			var u1: float = b[1]
			var v0: float = b[2]
			var v1: float = b[3]
			var rot := deg_to_rad(float(b[7])) if b.size() > 7 else 0.0
			var lu := Vector2(cos(rot), sin(rot))
			var lv2 := Vector2(-sin(rot), cos(rot))
			var cu := (u0 + u1) * 0.5
			var cv := (v0 + v1) * 0.5
			blocks.append({
				"c": d * cu + t * cv,
				"ax": d * lu.x + t * lu.y,
				"ay": d * lv2.x + t * lv2.y,
				"hu": (u1 - u0) * 0.5, "hv": (v1 - v0) * 0.5,
				"h": float(b[4]), "kind": String(b[5]),
				"ramp": String(b[6]) if b.size() > 6 else "",
				"sector": k,
			})
		var su: float = lv.SPAWN_U
		pads.append({"x": d.x * su, "z": d.y * su, "s": PAD_R_LEVEL, "k": k, "y": lv.SPAWN_H})
	# blocos mais altos por último: na tinta, o topo mais alto ganha onde dois blocos se sobrepõem
	blocks.sort_custom(func(p, q): return p.h < q.h)
	for i in blocks.size():
		blocks[i].id = i + 1
	# contorno: o setor tem pontos de 0 a 60 graus; o espelho e as três rotações fecham o polígono
	var pts := []
	for k in 3:
		var a0 := GameData.base_ang(k)
		var sect := []
		for o in lv.OUTLINE:
			sect.append([float(o[0]), float(o[1])])
		var full := []
		for i in range(sect.size() - 1, 0, -1):
			full.append([-sect[i][0], sect[i][1]])
		for o in sect:
			full.append(o)
		for o in full:
			if o[0] <= -60.0:
				continue
			var aa := a0 + deg_to_rad(o[0])
			pts.append(Vector2(cos(aa), sin(aa)) * float(o[1]))
	# ordena pelo ângulo para o polígono ficar simples
	pts.sort_custom(func(p, q): return p.angle() < q.angle())
	outline = PackedVector2Array(pts)
	var mx := 0.0
	for p in outline:
		mx = maxf(mx, maxf(absf(p.x), absf(p.y)))
	half = ceilf(mx + 1.0)


## Altura do topo do bloco b no ponto (x, z), considerando rampa.
func block_top(b: Dictionary, x: float, z: float) -> float:
	if b.ramp == "":
		return b.h
	var rel := Vector2(x, z) - (b.c as Vector2)
	var lu := rel.dot(b.ax)
	var f := clampf((lu + b.hu) / (2.0 * b.hu), 0.0, 1.0)
	if b.ramp == "-u":
		f = 1.0 - f
	return b.h * f


func block_contains(b: Dictionary, x: float, z: float, extra := 0.0) -> bool:
	var rel := Vector2(x, z) - (b.c as Vector2)
	return absf(rel.dot(b.ax)) <= b.hu + extra and absf(rel.dot(b.ay)) <= b.hv + extra


## Bloco cujo topo é a superfície em (x, z): o mais alto que cobre o ponto. -1 = chão.
func block_at(x: float, z: float) -> int:
	var best := -1
	var bh := -1.0
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		if block_contains(b, x, z):
			var h := block_top(b, x, z)
			if h > bh:
				bh = h
				best = i
	return best


func surface_height(x: float, z: float) -> float:
	var i := block_at(x, z)
	return 0.0 if i < 0 else block_top(blocks[i], x, z)


func _put(o: Dictionary, k: int) -> void:
	var a: float = GameData.base_ang(k) + o.a
	obs.append({"x": cos(a) * o.r, "z": sin(a) * o.r, "s": o.s, "center": false})


func inside(x: float, z: float, g := 0.0) -> bool:
	if shape == "level":
		var p := Vector2(x, z)
		if not Geometry2D.is_point_in_polygon(p, outline):
			return false
		if g <= 0.0:
			return true
		for i in outline.size():
			var c := Geometry2D.get_closest_point_to_segment(p, outline[i], outline[(i + 1) % outline.size()])
			if c.distance_to(p) < g:
				return false
		return true
	match shape:
		"circle":
			return x * x + z * z <= (m.R - g) * (m.R - g)
		"hex":
			for n in _HEX_N:
				if absf(x * n.x + z * n.y) > apothem - g:
					return false
			return true
		_:
			for c in circles:
				var dx: float = x - c.x
				var dz: float = z - c.z
				if dx * dx + dz * dz <= (c.r - g) * (c.r - g):
					return true
			return false


func obstacle_at(x: float, z: float, extra := 0.0) -> int:
	if shape == "level":
		for i in blocks.size():
			if blocks[i].ramp == "" and blocks[i].h > 0.5 and block_contains(blocks[i], x, z, extra):
				return i
		return -1
	for i in obs.size():
		var o: Dictionary = obs[i]
		var dx: float = x - o.x
		var dz: float = z - o.z
		var r: float = o.s + extra
		if dx * dx + dz * dz < r * r:
			return i
	return -1


func pad_at(x: float, z: float, extra := 0.0) -> int:
	for p in pads:
		var dx: float = x - p.x
		var dz: float = z - p.z
		var r: float = p.s + extra
		if dx * dx + dz * dz < r * r:
			return p.k
	return -1


## Segmentos da borda: [ax, az, bx, bz, nx, nz], com a normal apontando para fora.
func edges() -> Array:
	var out := []
	if shape == "level":
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			var n := Vector2(b.y - a.y, a.x - b.x).normalized()
			if n.dot((a + b) * 0.5) < 0.0:
				n = -n
			out.append([a.x, a.y, b.x, b.y, n.x, n.y])
		return out
	match shape:
		"circle":
			var n := 80
			for i in n:
				var a := float(i) / n * TAU
				var b := float(i + 1) / n * TAU
				out.append([cos(a) * m.R, sin(a) * m.R, cos(b) * m.R, sin(b) * m.R, cos((a + b) / 2.0), sin((a + b) / 2.0)])
		"hex":
			var vs := []
			for i in 6:
				var a := -PI / 2.0 + i * PI / 3.0
				vs.append(Vector2(cos(a), sin(a)) * m.R)
			for i in 6:
				var va: Vector2 = vs[i]
				var vb: Vector2 = vs[(i + 1) % 6]
				var na := -PI / 2.0 + (i + 0.5) * PI / 3.0
				for j in 6:
					var p0 := va.lerp(vb, j / 6.0)
					var p1 := va.lerp(vb, (j + 1) / 6.0)
					out.append([p0.x, p0.y, p1.x, p1.y, cos(na), sin(na)])
		_:
			for qi in circles.size():
				var q: Dictionary = circles[qi]
				var n := 72
				for i in n:
					var a := float(i) / n * TAU
					var b := float(i + 1) / n * TAU
					if _free(q, qi, a) and _free(q, qi, b):
						out.append([q.x + cos(a) * q.r, q.z + sin(a) * q.r, q.x + cos(b) * q.r, q.z + sin(b) * q.r, cos((a + b) / 2.0), sin((a + b) / 2.0)])
	return out


func _free(q: Dictionary, qi: int, a: float) -> bool:
	var x: float = q.x + cos(a) * q.r
	var z: float = q.z + sin(a) * q.r
	for oi in circles.size():
		if oi == qi:
			continue
		var o: Dictionary = circles[oi]
		if (x - o.x) * (x - o.x) + (z - o.z) * (z - o.z) < (o.r - 0.03) * (o.r - 0.03):
			return false
	return true


## Parâmetros do formato para os shaders do chão e do minimapa.
func shader_params(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("shape", {"circle": 0, "hex": 1, "level": 3}.get(shape, 2))
	mat.set_shader_parameter("radius", m.R)
	mat.set_shader_parameter("apothem", apothem)
	if circles.size() == 4:
		mat.set_shader_parameter("lobe0", Vector2(circles[1].x, circles[1].z))
		mat.set_shader_parameter("lobe1", Vector2(circles[2].x, circles[2].z))
		mat.set_shader_parameter("lobe2", Vector2(circles[3].x, circles[3].z))
		mat.set_shader_parameter("lobe_r", circles[1].r)
