class_name LevelBuilder
extends RefCounted
## Constrói as malhas e colisões dos mapas com alturas (formato "level" do ArenaGeo):
## topos com o shader do chão (recebem a tinta do chão), laterais com o shader de parede
## (recebem a tinta do atlas de paredes) e um corpo de colisão por bloco, marcado com o índice do bloco.

## Cores de contêiner: tons foscos, longe das cores dos três times.
const CONTAINER_COLORS := [Color("d9822b"), Color("dcb13c"), Color("e9e5dc"), Color("4d7d84"), Color("8c8f94"), Color("8a4f2e")]
const TOP_STYLE := {"deck": 1, "base": 1, "crate": 1, "container": 3, "concrete": 0, "metal": 4, "planter": 2, "hedge": 2, "stone": 0}
const WALL_KIND := {"container": 0, "concrete": 1, "deck": 2, "crate": 2, "base": 3, "metal": 4, "hedge": 5, "planter": 6, "stone": 6}


static func build(arena: Node3D, geo: ArenaGeo, paint: PaintLayer, sty: Dictionary, pattern_on: bool) -> void:
	var tops := {}
	var walls := {}
	var body_root := Node3D.new()
	body_root.name = "Blocks"
	arena.add_child(body_root)
	for bi in geo.blocks.size():
		var b: Dictionary = geo.blocks[bi]
		var kind: String = b.kind
		if not tops.has(kind):
			tops[kind] = SurfaceTool.new()
			tops[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
			walls[kind] = SurfaceTool.new()
			walls[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
		var tint := Color.WHITE
		if kind == "container":
			var key := int(round((b.c as Vector2).length() * 10.0)) * 7 + int(round(b.h * 10.0))
			# a cor de vértice chega crua no shader (linear), então converte daqui
			tint = (CONTAINER_COLORS[key % CONTAINER_COLORS.size()] as Color).srgb_to_linear()
			if b.h >= 3.5:
				tint = Color("d9822b").srgb_to_linear()  # a pilha do centro é sempre laranja: marco do mapa
		elif kind == "crate":
			tint = Color("d8b98c").srgb_to_linear()
		_block(b, bi, tops[kind], walls[kind], tint, paint)
		_collider(body_root, b, bi)
	_trims(arena, geo)
	var noise := _noise()
	for kind in tops:
		var tm := ShaderMaterial.new()
		tm.shader = load("res://shaders/ground.gdshader")
		tm.set_shader_parameter("paint_tex", paint.tex)
		tm.set_shader_parameter("noise_tex", noise)
		tm.set_shader_parameter("half_size", paint.half)
		tm.set_shader_parameter("paint_px", float(PaintLayer.IMG))
		tm.set_shader_parameter("shape", 3)
		tm.set_shader_parameter("style", TOP_STYLE.get(kind, 1))
		tm.set_shader_parameter("pattern_on", pattern_on)
		for k in 3:
			tm.set_shader_parameter(["team_a", "team_b", "team_c"][k], GameData.TEAMS[k].color)
		match kind:
			"container":
				tm.set_shader_parameter("floor_a", Color(0.92, 0.92, 0.92))
			"concrete":
				tm.set_shader_parameter("floor_a", Color("b5b0a6"))
				tm.set_shader_parameter("floor_b", Color("aaa59b"))
				tm.set_shader_parameter("grout", Color("7d786f"))
				tm.set_shader_parameter("ring_on", false)
			"metal":
				tm.set_shader_parameter("floor_a", Color("3b3d44"))
			"deck", "base":
				tm.set_shader_parameter("floor_a", Color("8a7660"))
				tm.set_shader_parameter("floor_b", Color("776350"))
				tm.set_shader_parameter("grout", Color("3e352c"))
			"planter":
				# grama escura e puxada para o azul, para a tinta verde-limão do Mangue se destacar
				tm.set_shader_parameter("floor_a", Color("3f5f48"))
				tm.set_shader_parameter("floor_b", Color("4f6d50"))
				tm.set_shader_parameter("grout", Color("6b5236"))
			"hedge":
				tm.set_shader_parameter("floor_a", Color("2f4d3a"))
				tm.set_shader_parameter("floor_b", Color("3b5a42"))
				tm.set_shader_parameter("grout", Color("2e4a22"))
			"stone":
				tm.set_shader_parameter("floor_a", Color("c9c2b6"))
				tm.set_shader_parameter("floor_b", Color("bdb5a8"))
				tm.set_shader_parameter("grout", Color("8f887c"))
				tm.set_shader_parameter("ring_on", false)
			"crate":
				tm.set_shader_parameter("floor_a", Color("a8865c"))
				tm.set_shader_parameter("floor_b", Color("98774f"))
				tm.set_shader_parameter("grout", Color("4a3a2a"))
			_:
				tm.set_shader_parameter("floor_a", sty.floor_a)
				tm.set_shader_parameter("floor_b", sty.floor_b)
				tm.set_shader_parameter("grout", sty.grout)
		var mi := MeshInstance3D.new()
		mi.mesh = tops[kind].commit()
		mi.material_override = tm
		arena.add_child(mi)
		var wm := ShaderMaterial.new()
		wm.shader = load("res://shaders/wall.gdshader")
		wm.set_shader_parameter("paint_tex", paint.wall_tex)
		wm.set_shader_parameter("noise_tex", noise)
		wm.set_shader_parameter("atlas_px", Vector2(PaintLayer.WALL_W, PaintLayer.WALL_H))
		wm.set_shader_parameter("kind", WALL_KIND.get(kind, 1))
		for k in 3:
			wm.set_shader_parameter(["team_a", "team_b", "team_c"][k], GameData.TEAMS[k].color)
		var bc := {"container": Color(0.82, 0.82, 0.82), "concrete": Color("b9b3a8"), "deck": Color("6f5b49"), "crate": Color("a8865c"), "base": Color("4a4c52"), "metal": Color("3b3d44"), "hedge": Color("35573f"), "planter": Color("b8ae9c"), "stone": Color("c2baac")}
		wm.set_shader_parameter("base_color", bc.get(kind, Color("9a948a")))
		var wi := MeshInstance3D.new()
		wi.mesh = walls[kind].commit()
		wi.material_override = wm
		arena.add_child(wi)


## Acabamento modelado dos blocos (Fase B): quinas, frisos e réguas que não pintam, por cima das
## laterais lisas que recebem tinta. Dá volume de objeto de verdade sem mexer na tinta nem na colisão.
static func _trims(arena: Node3D, geo: ArenaGeo) -> void:
	var parts := {}  # cor -> Array de Transform3D (caixa unitária)
	var add := func(col: Color, xf: Transform3D) -> void:
		if not parts.has(col):
			parts[col] = []
		parts[col].append(xf)
	var steel := Color("2b2f36")
	var steel_light := Color("4a5058")
	var wood_dark := Color("5a4030")
	var cap_stone := Color("d9d3c7")
	var cap_concrete := Color("c9c4ba")
	for b in geo.blocks:
		if b.ramp != "" or b.h < 0.45:
			continue
		var c3 := Vector3(b.c.x, 0, b.c.y)
		var ax := Vector3(b.ax.x, 0, b.ax.y)
		var ay := Vector3(b.ay.x, 0, b.ay.y)
		var hu: float = b.hu
		var hv: float = b.hv
		var h: float = b.h
		var basis_of := func(size: Vector3) -> Basis:
			return Basis(ax * size.x, Vector3.UP * size.y, ay * size.z)
		var corners := [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]
		match String(b.kind):
			"container", "crate":
				var t := 0.11 if b.kind == "container" else 0.08
				var col: Color = steel if b.kind == "container" else wood_dark
				for q in corners:
					var pos: Vector3 = c3 + ax * (hu - t * 0.5 + 0.01) * q.x + ay * (hv - t * 0.5 + 0.01) * q.y + Vector3(0, h * 0.5, 0)
					add.call(col, Transform3D(basis_of.call(Vector3(t, h + 0.02, t)), pos))
				# réguas em cima e embaixo, nos quatro lados
				for y in [h - 0.05, 0.06]:
					for sgn in [-1.0, 1.0]:
						add.call(col, Transform3D(basis_of.call(Vector3(t * 0.7, 0.1, hv * 2.0)), c3 + ax * (hu + 0.005) * sgn + Vector3(0, y, 0)))
						add.call(col, Transform3D(basis_of.call(Vector3(hu * 2.0, 0.1, t * 0.7)), c3 + ay * (hv + 0.005) * sgn + Vector3(0, y, 0)))
				if b.kind == "container":
					# portas no lado curto: duas barras de trava verticais e a dobradiça
					var short_u: bool = hu < hv
					var face_n: Vector3 = ax if short_u else ay
					var face_t: Vector3 = ay if short_u else ax
					var half_w: float = hv if short_u else hu
					var off: float = (hu if short_u else hv) + 0.03
					for k in [-0.55, -0.2, 0.2, 0.55]:
						var bpos: Vector3 = c3 + face_n * off + face_t * half_w * k + Vector3(0, h * 0.5, 0)
						var bb := Basis(face_t * 0.045, Vector3.UP * (h - 0.3), face_n * 0.045)
						add.call(steel_light, Transform3D(bb, bpos))
			"concrete", "stone", "planter":
				# beiral de cima: pedra mais clara, um pouco para fora, só nas bordas
				var col2: Color = cap_stone if b.kind != "concrete" else cap_concrete
				for sgn in [-1.0, 1.0]:
					add.call(col2, Transform3D(basis_of.call(Vector3(0.09, 0.07, hv * 2.0 + 0.18)), c3 + ax * (hu + 0.045) * sgn + Vector3(0, h - 0.02, 0)))
					add.call(col2, Transform3D(basis_of.call(Vector3(hu * 2.0 + 0.18, 0.07, 0.09)), c3 + ay * (hv + 0.045) * sgn + Vector3(0, h - 0.02, 0)))
			"deck":
				for q in corners:
					var pos2: Vector3 = c3 + ax * (hu - 0.06) * q.x + ay * (hv - 0.06) * q.y + Vector3(0, h * 0.5, 0)
					add.call(wood_dark, Transform3D(basis_of.call(Vector3(0.14, h + 0.06, 0.14)), pos2))
	var box := BoxMesh.new()
	for col in parts:
		var arr: Array = parts[col]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = box
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, arr[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.55 if col == steel or col == steel_light else 0.85
		m.metallic = 0.35 if col == steel or col == steel_light else 0.0
		mi.material_override = m
		arena.add_child(mi)


static func _noise() -> NoiseTexture2D:
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	nt.noise = fn
	return nt


## Triângulo com a frente voltada para n (o Godot desenha a frente no sentido horário).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, uv: Array, uv2: Array) -> void:
	var pts := [a, b, c]
	var u1 := uv.duplicate()
	var u2 := uv2.duplicate()
	if (b - a).cross(c - a).dot(n) > 0.0:
		pts = [a, c, b]
		u1 = [uv[0], uv[2], uv[1]]
		u2 = [uv2[0], uv2[2], uv2[1]]
	for i in 3:
		st.set_normal(n)
		st.set_color(col)
		st.set_uv(u1[i])
		st.set_uv2(u2[i])
		st.add_vertex(pts[i])


static func _quad(st: SurfaceTool, p: Array, n: Vector3, col: Color, uv: Array, uv2: Array) -> void:
	_tri(st, p[0], p[1], p[2], n, col, [uv[0], uv[1], uv[2]], [uv2[0], uv2[1], uv2[2]])
	_tri(st, p[0], p[2], p[3], n, col, [uv[0], uv[2], uv[3]], [uv2[0], uv2[2], uv2[3]])


static func _block(b: Dictionary, bi: int, top: SurfaceTool, wall: SurfaceTool, tint: Color, paint: PaintLayer) -> void:
	var c: Vector2 = b.c
	var ax: Vector2 = b.ax
	var ay: Vector2 = b.ay
	var hu: float = b.hu
	var hv: float = b.hv
	var h: float = b.h
	# cantos no sentido: (-u,-v), (+u,-v), (+u,+v), (-u,+v)
	var cs := [c - ax * hu - ay * hv, c + ax * hu - ay * hv, c + ax * hu + ay * hv, c - ax * hu + ay * hv]
	var hs := [h, h, h, h]
	if b.ramp == "+u":
		hs = [0.0, h, h, 0.0]
	elif b.ramp == "-u":
		hs = [h, 0.0, 0.0, h]
	var tp := []
	for i in 4:
		tp.append(Vector3(cs[i].x, hs[i], cs[i].y))
	var tn: Vector3 = (tp[1] - tp[0]).cross(tp[3] - tp[0]).normalized()
	if tn.y < 0.0:
		tn = -tn
	var z2 := Vector2.ZERO
	_quad(top, tp, tn, tint, [z2, z2, z2, z2], [Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1)])
	# laterais: lado 0 = +u (cantos 1-2), 1 = -u (3-0), 2 = +v (2-3), 3 = -v (0-1)
	var sides := [[1, 2, ax], [3, 0, -ax], [2, 3, ay], [0, 1, -ay]]
	for side in 4:
		var i0: int = sides[side][0]
		var i1: int = sides[side][1]
		var n2: Vector2 = sides[side][2]
		var n := Vector3(n2.x, 0, n2.y)
		var a0 := Vector3(cs[i0].x, 0, cs[i0].y)
		var a1 := Vector3(cs[i1].x, 0, cs[i1].y)
		var h0: float = hs[i0]
		var h1: float = hs[i1]
		if h0 < 0.01 and h1 < 0.01:
			continue
		var w := (cs[i0] as Vector2).distance_to(cs[i1])
		var fi: int = paint.face_of.get("%d:%d" % [bi, side], -1)
		var uv2s := [Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1), Vector2(-1, -1)]
		if fi >= 0:
			var f: Dictionary = paint.faces[fi]
			# s cresce ao longo de f.t; descobre de que lado cada canto está
			var s0: float = ((cs[i0] as Vector2) - (f.c as Vector2)).dot(f.t)
			var s1: float = ((cs[i1] as Vector2) - (f.c as Vector2)).dot(f.t)
			var pu := func(s: float, y: float) -> Vector2:
				return Vector2((f.x0 + (s + f.w * 0.5) / PaintLayer.WALL_PX) / PaintLayer.WALL_W, (f.y0 + (f.h - y) / PaintLayer.WALL_PX) / PaintLayer.WALL_H)
			uv2s = [pu.call(s0, 0.0), pu.call(s1, 0.0), pu.call(s1, h1), pu.call(s0, h0)]
		var pts := [a0, a1, a1 + Vector3(0, h1, 0), a0 + Vector3(0, h0, 0)]
		var uvs := [Vector2(0, 0), Vector2(w, 0), Vector2(w, h1), Vector2(0, h0)]
		if h0 < 0.01:
			_tri(wall, pts[0], pts[1], pts[2], n, tint, [uvs[0], uvs[1], uvs[2]], [uv2s[0], uv2s[1], uv2s[2]])
		elif h1 < 0.01:
			_tri(wall, pts[0], pts[1], pts[3], n, tint, [uvs[0], uvs[1], uvs[3]], [uv2s[0], uv2s[1], uv2s[3]])
		else:
			_quad(wall, pts, n, tint, uvs, uv2s)


static func _collider(root: Node3D, b: Dictionary, bi: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("block", bi)
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var c: Vector2 = b.c
	var ax: Vector2 = b.ax
	var ay: Vector2 = b.ay
	if b.ramp == "":
		var bs := BoxShape3D.new()
		bs.size = Vector3(b.hu * 2.0, b.h, b.hv * 2.0)
		cs.shape = bs
		var basis := Basis(Vector3(ax.x, 0, ax.y), Vector3.UP, Vector3(ay.x, 0, ay.y))
		cs.transform = Transform3D(basis, Vector3(c.x, b.h * 0.5, c.y))
	else:
		var hu: float = b.hu
		var hv: float = b.hv
		var hi := 1.0 if b.ramp == "+u" else -1.0
		var pts := PackedVector3Array()
		for sv in [-1.0, 1.0]:
			for su in [-1.0, 1.0]:
				var p2: Vector2 = c + ax * hu * su + ay * hv * sv
				pts.append(Vector3(p2.x, 0.0, p2.y))
			var top2: Vector2 = c + ax * hu * hi + ay * hv * sv
			pts.append(Vector3(top2.x, b.h, top2.y))
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		cs.shape = sh
	body.add_child(cs)
