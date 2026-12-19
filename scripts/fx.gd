class_name Fx
extends MultiMeshInstance3D
## Gotas de tinta voando (respingos, explosões, renascimento). Só visual.

const MAX := 600
var parts: Array = []


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 8
	s.rings = 4
	mm.mesh = s
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.25
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func burst(pos: Vector3, c: Color, n: int, spd := 3.5, up := 3.5) -> void:
	if not Save.data.settings.fx:
		return
	for i in n:
		if parts.size() >= MAX:
			return
		var a := randf() * TAU
		var s := randf_range(0.3, 1.0) * spd
		parts.append({"p": pos, "v": Vector3(cos(a) * s, randf_range(0.4, 1.0) * up, sin(a) * s), "life": randf_range(0.35, 0.8), "r": randf_range(0.03, 0.08), "c": c})


func ring(pos: Vector3, c: Color) -> void:
	if not Save.data.settings.fx:
		return
	for i in 18:
		var a := i / 18.0 * TAU
		parts.append({"p": pos + Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), "v": Vector3(cos(a) * 1.8, randf_range(2.8, 4.0), sin(a) * 1.8), "life": 0.6, "r": 0.06, "c": c})


func _process(delta: float) -> void:
	var mm := multimesh
	var n := 0
	for i in range(parts.size() - 1, -1, -1):
		var q: Dictionary = parts[i]
		q.life -= delta
		q.v.y -= 14.0 * delta
		q.p += q.v * delta
		if q.life <= 0.0 or q.p.y < 0.0:
			parts.remove_at(i)
	for q in parts:
		if n >= MAX:
			break
		var r: float = q.r * clampf(q.life * 3.0, 0.2, 1.0)
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * r), q.p))
		mm.set_instance_color(n, q.c)
		n += 1
	mm.visible_instance_count = n
