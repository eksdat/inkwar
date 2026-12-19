class_name ProjectileSystem
extends Node3D
## Tiros, balões e bombas. Todos os computadores simulam os tiros para mostrar na tela;
## só o servidor decide acertos, dano e tinta no chão.
##
## Formato de cada tiro (15 números): tipo, id do jogador, time, origem xyz,
## velocidade xyz (ou alvo xyz no balão), vida (ou duração/pavio), dano, respingo, rastro, raio do rastro, livre.

const N := 15
const HIT_R := 0.5

var game = null
var shots: Array = []
var _mm: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 10
		s.rings = 6
		mm.mesh = s
		mm.instance_count = 700
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = CharacterVisual.mat(GameData.TEAMS[k].color, 0.2, 0.0, 0.6)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_mm.append(mi)


## lead: segundos que o tiro já andou quando chegou (compensação do atraso do atirador).
func spawn(specs: PackedFloat32Array, lead := 0.0) -> void:
	var i := 0
	while i + N <= specs.size():
		var o := Vector3(specs[i + 3], specs[i + 4], specs[i + 5])
		var v := Vector3(specs[i + 6], specs[i + 7], specs[i + 8])
		var k := int(specs[i])
		var start := o + v * lead if k == 0 else o
		shots.append({
			"k": k, "pid": game.pid_of_slot(int(specs[i + 1])), "team": int(specs[i + 2]),
			"pos": start, "from": o, "vel": v, "to": v, "life": specs[i + 9], "t": lead if k < 2 else 0.0,
			"dmg": specs[i + 10], "splat": specs[i + 11], "trail": specs[i + 12], "tr": specs[i + 13],
			"tacc": 0.0, "landed": false,
		})
		i += N


func clear() -> void:
	shots.clear()


func _physics_process(delta: float) -> void:
	if game == null:
		return
	var auth: bool = multiplayer.is_server()
	var space := get_world_3d().direct_space_state
	for idx in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[idx]
		var dead := false
		match int(s.k):
			0:
				dead = _step_shot(s, delta, space, auth)
			1:
				dead = _step_lob(s, delta, auth)
			_:
				dead = _step_bomb(s, delta, space, auth)
		if dead:
			shots.remove_at(idx)


func _enemy_pad(x: float, z: float, team: int) -> bool:
	var k: int = game.geo.pad_at(x, z)
	return k >= 0 and k != team


func _step_shot(s: Dictionary, delta: float, space: PhysicsDirectSpaceState3D, auth: bool) -> bool:
	s.t += delta
	var g := 3.0 if s.t < s.life else 32.0
	s.vel.y -= g * delta
	var from: Vector3 = s.pos
	var to: Vector3 = from + s.vel * delta
	var team: int = s.team
	var col: Color = GameData.TEAMS[team].color
	if auth and s.trail > 0.0:
		s.tacc += from.distance_to(to)
		var gap: float = s.trail * GameData.TRAIL_GAP
		while s.tacc >= gap:
			s.tacc -= gap
			var floor_y: float = game.paint.surface_height(to.x, to.z)
			if to.y - floor_y < 2.2:
				game.queue_stamp(to.x, to.z, s.tr, team, s.pid, floor_y)
	if _enemy_pad(to.x, to.z, team):
		game.fx.burst(to, Color(1, 1, 1), 3, 1.5, 1.5)
		return true
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := space.intersect_ray(q)
	var victim = game.player_on_segment(from, to, team, HIT_R)
	if victim != null and (hit.is_empty() or from.distance_to(victim.global_position) < from.distance_to(hit.position)):
		if auth:
			game.hurt(victim, s.dmg, s.pid)
			game.queue_splat(to.x, to.z, s.splat * 0.55, team, s.pid, victim.global_position.y)
		game.fx.burst(to, col, 5, 2.5, 2.0)
		return true
	if not hit.is_empty():
		var p: Vector3 = hit.position
		if auth:
			var floor_hit: bool = hit.normal.y > 0.5
			if floor_hit:
				game.queue_splat(p.x, p.z, s.splat, team, s.pid, p.y, Vector2(s.vel.x, s.vel.z).normalized())
			else:
				_wall_hit(hit, team, s)
		game.fx.burst(p, col, 3, 1.8, 2.0)
		return true
	if to.y < -3.0:
		return true
	s.pos = to
	return false


## Tiro que bateu numa parede: pinta a parede (se for de pintar) e um pouco do chão logo embaixo.
func _wall_hit(hit: Dictionary, team: int, s: Dictionary) -> void:
	var p: Vector3 = hit.position
	var col = hit.get("collider")
	var bi := -1
	if col and col.has_meta("block"):
		bi = int(col.get_meta("block"))
	var fi: int = game.paint.face_for_hit(bi, hit.normal)
	if fi >= 0:
		var fc: Vector2 = game.paint.face_coords(fi, p)
		game.queue_wall(fi, fc.x, fc.y, s.splat * 0.8, team, s.pid)
	var below := p + (hit.normal as Vector3) * 0.3
	var fy: float = game.paint.surface_height(below.x, below.z)
	if p.y - fy < 1.2:
		game.queue_splat(below.x, below.z, s.splat * 0.5, team, s.pid, fy)


func _step_lob(s: Dictionary, delta: float, auth: bool) -> bool:
	s.t += delta
	var u := minf(1.0, s.t / maxf(0.05, s.life))
	var from: Vector3 = s.from
	var target: Vector3 = s.to
	var p := from.lerp(target, u)
	p.y = lerpf(from.y, target.y + 0.05, u) + sin(u * PI) * 2.6
	s.pos = p
	if u < 1.0:
		return false
	var team: int = s.team
	if _enemy_pad(target.x, target.z, team):
		game.fx.burst(target, Color(1, 1, 1), 8, 2.0, 2.0)
		return true
	if auth:
		game.queue_splat(target.x, target.z, s.splat, team, s.pid, target.y)
		game.area_damage(target, s.splat + 0.25, s.dmg, team, s.pid)
	game.fx.burst(target + Vector3(0, 0.2, 0), GameData.TEAMS[team].color, 16, 4.5, 4.0)
	game.sound_at("splat", target)
	return true


func _step_bomb(s: Dictionary, delta: float, space: PhysicsDirectSpaceState3D, auth: bool) -> bool:
	s.t += delta
	var team: int = s.team
	if not s.landed:
		s.vel.y -= 18.0 * delta
		var from: Vector3 = s.pos
		var to: Vector3 = from + s.vel * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
		if not hit.is_empty():
			s.pos = hit.position + hit.normal * 0.12
			if hit.normal.y > 0.5:
				s.landed = true
				s.vel = Vector3.ZERO
			else:
				s.vel = s.vel.bounce(hit.normal) * 0.4
		else:
			s.pos = to
		if s.pos.y < -3.0:
			return true
		if _enemy_pad(s.pos.x, s.pos.z, team):
			game.fx.burst(s.pos, Color(1, 1, 1), 6, 2.0, 2.0)
			return true
		return false
	s.life -= delta
	if s.life > 0.0:
		return false
	var p: Vector3 = s.pos
	if auth:
		game.queue_splat(p.x, p.z, s.splat, team, s.pid, p.y - 0.12)
		game.area_damage(p, s.splat + 0.2, s.dmg, team, s.pid)
	game.fx.burst(p + Vector3(0, 0.2, 0), GameData.TEAMS[team].color, 26, 6.0, 5.0)
	game.sound_at("boom", p)
	game.shake_at(p, 6.0)
	return true


func _process(_delta: float) -> void:
	var counts := [0, 0, 0]
	for s in shots:
		var k: int = s.team
		var n: int = counts[k]
		if n >= 700:
			continue
		var tf: Transform3D
		match int(s.k):
			0:
				var v: Vector3 = s.vel
				var r: float = 0.05 + s.tr * 0.35
				var b := Basis.looking_at(v.normalized(), Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.FORWARD)
				tf = Transform3D(b * Basis.from_scale(Vector3(r, r, r * 2.3)), s.pos)
			1:
				tf = Transform3D(Basis.from_scale(Vector3(0.2, 0.24, 0.2)), s.pos)
			_:
				var pulse := 1.0 + (0.25 * sin(s.t * 30.0) if s.landed else 0.0)
				tf = Transform3D(Basis.from_scale(Vector3.ONE * 0.16 * pulse), s.pos)
		_mm[k].multimesh.set_instance_transform(n, tf)
		counts[k] = n + 1
	for k in 3:
		_mm[k].multimesh.visible_instance_count = counts[k]
