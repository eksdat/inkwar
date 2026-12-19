class_name SwimForm
extends Node3D
## Forma de nado do InkWar: o personagem vira uma "gota" de tinta do time, com dois olhos grandes.
## Desenho próprio do InkWar (não é lula nem polvo): gota achatada com cauda, brilho molhado e olhos.
##
## A forma só cuida do visual. Quem decide velocidade, recarga e escalada é o Player.
## Na própria tinta ela afunda e, para os inimigos, some quando parada; em movimento deixa ondinhas.

const RIPPLE_EVERY := 0.11
const RIPPLE_LIFE := 0.55

var team_color := Color.WHITE
var body: MeshInstance3D
var eyes: Node3D
var _mat: StandardMaterial3D
var _ripple_t := 0.0
var _ripples: Array = []     # {node, t}
var _t := 0.0


func build(color: Color) -> void:
	team_color = color
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	_mat.roughness = 0.12
	_mat.clearcoat_enabled = true
	_mat.clearcoat = 1.0
	_mat.clearcoat_roughness = 0.05
	_mat.rim_enabled = true
	_mat.rim = 0.35
	_mat.rim_tint = 0.6
	body = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 24
	sm.rings = 12
	body.mesh = sm
	body.material_override = _mat
	body.scale = Vector3(0.62, 0.34, 0.8)
	body.position.y = 0.16
	add_child(body)
	# cauda: gota mais fina atrás, como tinta escorrendo
	var tail := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.5
	tm.height = 1.0
	tm.radial_segments = 16
	tm.rings = 8
	tail.mesh = tm
	tail.material_override = _mat
	tail.scale = Vector3(0.3, 0.2, 0.5)
	tail.position = Vector3(0, 0.12, -0.42)
	add_child(tail)
	# olhos: brancos grandes, pupila escura e um ponto de brilho
	eyes = Node3D.new()
	add_child(eyes)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.97, 0.97, 0.95)
	white.roughness = 0.2
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.05, 0.08)
	dark.roughness = 0.1
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color.WHITE
	for sx in [-1.0, 1.0]:
		var e := _sphere(0.085, white)
		e.position = Vector3(0.11 * sx, 0.27, 0.22)
		eyes.add_child(e)
		var p := _sphere(0.048, dark)
		p.position = Vector3(0.11 * sx, 0.275, 0.29)
		eyes.add_child(p)
		var s := _sphere(0.016, shine)
		s.position = Vector3(0.11 * sx + 0.02, 0.3, 0.33)
		eyes.add_child(s)


func _sphere(r: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## speed: velocidade horizontal (m/s); sunk: está na própria tinta; on_wall: subindo parede.
## ripples: deixa ondinhas no chão (quem está nadando na própria tinta e se mexendo).
func animate(delta: float, speed: float, sunk: bool, on_wall: bool, ripples: bool, world: Node, ground_y: float) -> void:
	_t += delta
	var k := clampf(speed / 8.0, 0.0, 1.0)
	# estica para a frente com a velocidade e balança de leve
	var wob := sin(_t * (6.0 + 10.0 * k)) * 0.04
	body.scale = Vector3(0.62 - 0.1 * k + wob, 0.34 - 0.06 * k - wob * 0.5, 0.8 + 0.35 * k)
	var target_y := -0.17 if sunk else 0.0
	if on_wall:
		target_y = 0.2
	position.y = lerpf(position.y, target_y, 1.0 - exp(-delta * 14.0))
	rotation.x = lerpf(rotation.x, -1.2 if on_wall else 0.0, 1.0 - exp(-delta * 12.0))
	# ondinhas
	if ripples and speed > 1.2 and world:
		_ripple_t -= delta
		if _ripple_t <= 0.0:
			_ripple_t = RIPPLE_EVERY
			_spawn_ripple(world, Vector3(global_position.x, ground_y + 0.03, global_position.z))
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r.t += delta
		var u: float = r.t / RIPPLE_LIFE
		var n: MeshInstance3D = r.node
		if u >= 1.0:
			n.queue_free()
			_ripples.remove_at(i)
			continue
		var s := 0.45 + 1.1 * u
		n.scale = Vector3(s, 1.0, s)
		(n.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - u)


func _spawn_ripple(world: Node, pos: Vector3) -> void:
	if _ripples.size() > 10:
		return
	var n := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 24
	tm.ring_segments = 4
	n.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(team_color.lightened(0.45), 0.55)
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(n)
	n.global_position = pos
	n.scale = Vector3(0.45, 1.0, 0.45)
	_ripples.append({"node": n, "t": 0.0})


func clear_ripples() -> void:
	for r in _ripples:
		(r.node as Node).queue_free()
	_ripples.clear()


func _exit_tree() -> void:
	clear_ripples()
