class_name BotBrain
extends RefCounted
## Comportamento dos bots (roda só no servidor). Gera a mesma "entrada" que um humano:
## para onde andar, para onde olhar, onde mirar e quando atirar, pular ou jogar bomba.
## Estados: pintar (procura chão que não é do time), lutar (inimigo visível) e recarregar.

var p: Player
var game = null
var t := 0.0
var mode := "paint"
var goal = null            # Vector2 ou null
var goal_t := 0.0
var enemy: Player = null
var see := 0.0
var noise := Vector2.ZERO
var charge_goal := 0.8
var strafe := 1.0
var chk_t := 1.1
var chk_pos := Vector3.ZERO
var sweep := 0.0
var dry := false
var unstuck := 0.0
var uang := 0.0
var want_jump := false
var path := PackedVector3Array()
var path_i := 0
var path_t := 0.0
var path_goal := Vector2(INF, INF)


func _init(player: Player, g) -> void:
	p = player
	game = g
	strafe = 1.0 if randf() < 0.5 else -1.0
	sweep = randf() * TAU
	t = randf() * 0.4


func _pos2() -> Vector2:
	return Vector2(p.global_position.x, p.global_position.z)


func think(delta: float) -> Dictionary:
	var D: Dictionary = GameData.DIFF[game.diff]
	var w: Dictionary = p.w
	t -= delta
	goal_t += delta
	if t <= 0.0:
		t = randf_range(0.28, 0.55)
		_decide(D)
	chk_t -= delta
	if chk_t <= 0.0:
		chk_t = 1.1
		if p.global_position.distance_to(chk_pos) < 0.35 and mode != "refill" and p.move_mag > 0.3:
			goal = null
			strafe *= -1.0
			unstuck = 0.7
			uang = randf() * TAU
			want_jump = true
		chk_pos = p.global_position
	var pos := _pos2()
	var mv := Vector2.ZERO
	var fire := false
	var sub := false
	var jump := false
	var yaw := p.yaw
	var aim := p.aim_point
	var e: Player = enemy if enemy and enemy.alive and not enemy.in_own_pad() else null
	if e:
		var ep := Vector2(e.global_position.x, e.global_position.z)
		var dv := ep - pos
		var d := maxf(dv.length(), 0.01)
		var u := dv / d
		var want := 0.0 if w.kind == "roll" else float(w.range) * (0.75 if w.kind == "lob" else 0.66)
		var rad := 1.0 if d > want + 0.75 else (-0.8 if d < want - 1.25 else 0.0)
		if w.kind == "roll":
			rad = 1.0
		var perp := Vector2(-u.y, u.x)
		mv = u * rad + perp * strafe * 0.75
		if randf() < delta * 0.6:
			strafe *= -1.0
		var lead: float = d / maxf(1.0, float(w.speed))
		var target := e.global_position + Vector3(0, 0.6, 0) + e.velocity * lead * 0.8
		var dir := target - p.muzzle()
		dir = dir.rotated(Vector3.UP, noise.x)
		yaw = atan2(dir.x, dir.z)
		aim = p.muzzle() + dir + Vector3(0, noise.y * d, 0)
		see += delta
		var in_range := d < float(w.range) * 1.02
		match w.kind:
			"roll":
				fire = true
			"charge":
				fire = see > D.react and p.charge < charge_goal
			_:
				fire = see > D.react and in_range
		if d < 7.5 and p.ink > p.cap * 0.75 and randf() < delta * 0.35:
			sub = true
		if randf() < delta * 0.12:
			jump = true
	else:
		see = 0.0
		var g2: Vector2
		if mode == "refill" and goal != null:
			g2 = goal
			if g2.distance_to(pos) < 0.55:
				g2 = pos
			if goal_t > 6.0:
				var o = _own_cell_near()
				if o != null:
					goal = o
				goal_t = 0.0
		else:
			if goal == null or goal_t > 5.0 or (goal as Vector2).distance_to(pos) < 1.0:
				goal = _paint_target()
				goal_t = 0.0
			g2 = goal
		var dv2 := g2 - pos
		var d2 := dv2.length()
		var step: Variant = _next_step(g2, delta)
		if step != null:
			dv2 = (step as Vector2) - pos
			if dv2.length() > 0.05:
				mv = dv2.normalized()
		elif d2 > 0.1:
			mv = dv2 / d2
		sweep += delta * 3.2
		var base_yaw := atan2(dv2.x, dv2.y) if d2 > 0.1 else p.yaw
		yaw = base_yaw + (0.0 if w.kind == "roll" else sin(sweep) * 0.55)
		var f := Vector3(sin(yaw), 0, cos(yaw))
		aim = p.global_position + f * float(w.range) * 0.85
		if mode != "refill" and not dry:
			match w.kind:
				"roll":
					fire = d2 > 0.1
				"charge":
					fire = p.charge < 0.55
				_:
					fire = randf() < 0.93
	if unstuck > 0.0:
		unstuck -= delta
		mv = Vector2(cos(uang), sin(uang))
	elif not game.nav_map.is_valid():
		mv = _steer(mv)
	if want_jump:
		jump = true
		want_jump = false
	var mv3 := Vector3(mv.x, 0, mv.y) * float(D.acc)
	# desliza na própria tinta para recarregar ou para atravessar trechos já pintados
	var own_here: bool = game.paint.owner_at(p.global_position.x, p.global_position.z) == p.team + 1
	var slide := e == null and own_here and (mode == "refill" or (not fire and mv.length() > 0.5))
	return {"move": mv3, "yaw": yaw, "aim": aim, "fire": fire and not slide, "sub": sub, "jump": jump, "slide": slide}


func _decide(D: Dictionary) -> void:
	var w: Dictionary = p.w
	if p.ink < p.cap * 0.15:
		dry = true
	if p.ink > p.cap * 0.55:
		dry = false
	var vis: float = (float(w.range) * 1.3 + 2.0) * float(D.vis)
	var best: Player = null
	var bd := vis
	if not dry:
		for pid in game.players:
			var o: Player = game.players[pid]
			if o.team == p.team or not o.alive or o.shield > 0.6 or o.in_own_pad():
				continue
			var d := p.global_position.distance_to(o.global_position)
			# quem nada na própria tinta some de vista: o bot só nota de perto ou pelas ondinhas
			if o.swim_form and not o.climbing and game.paint.owner_at(o.global_position.x, o.global_position.z) == o.team + 1:
				var moving := Vector2(o.velocity.x, o.velocity.z).length() > 1.2
				if d > (6.0 if moving else 2.5):
					continue
			if d < bd and (w.kind == "lob" or game.los(p.head_pos(), o.head_pos())):
				best = o
				bd = d
	if best != enemy:
		see = 0.0
	enemy = best
	noise = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * float(D.err)
	charge_goal = randf_range(0.72, 0.98)
	if best == null and dry:
		if mode != "refill":
			mode = "refill"
			var o = _own_cell_near()
			var pad: Dictionary = game.geo.pads[p.team]
			goal = o if o != null else Vector2(pad.x, pad.z)
			goal_t = 0.0
	elif mode == "refill":
		mode = "paint"
		goal = null


## Próximo ponto do caminho até g (mapas com alturas). null = ir reto.
func _next_step(g: Vector2, delta: float):
	if not game.nav_map.is_valid() or NavigationServer3D.map_get_iteration_id(game.nav_map) == 0:
		return null
	path_t -= delta
	if path_goal.distance_to(g) > 0.5 or path_t <= 0.0 or path_i >= path.size():
		path_goal = g
		path_t = 0.8
		var gy: float = game.paint.surface_height(g.x, g.y)
		var to := NavigationServer3D.map_get_closest_point(game.nav_map, Vector3(g.x, gy, g.y))
		path = NavigationServer3D.map_get_path(game.nav_map, p.global_position, to, true)
		path_i = 1
	while path_i < path.size():
		var w := path[path_i]
		if Vector2(w.x - p.global_position.x, w.z - p.global_position.z).length() > 0.45:
			return Vector2(w.x, w.z)
		path_i += 1
	return null


func _paint_target() -> Vector2:
	var best := Vector2.ZERO
	var bs := -INF
	var tv := p.team + 1
	var pos := _pos2()
	for i in 16:
		var a := randf() * TAU
		var r := randf_range(1.75, 10.75)
		var q := pos + Vector2(cos(a), sin(a)) * r
		if game.paint.cell_flag(q.x, q.y) != 0 and game.paint.cell_flag(q.x, q.y) != 2:
			continue
		var pk: int = game.geo.pad_at(q.x, q.y, 0.5)
		if pk >= 0 and pk != p.team:
			continue
		var o: int = game.paint.owner_at(q.x, q.y)
		var s := 0.0 if o == tv else (1.0 if o == 0 else 1.3)
		s -= r / 22.0
		s -= q.length() / 65.0
		s += randf() * 0.25
		if s > bs:
			bs = s
			best = q
	if bs == -INF:
		return Vector2(randf_range(-2, 2), randf_range(-2, 2))
	return best


func _own_cell_near():
	var best = null
	var bd := INF
	var tv := p.team + 1
	var pos := _pos2()
	for i in 24:
		var a := randf() * TAU
		var r := randf_range(0.5, 6.5)
		var q := pos + Vector2(cos(a), sin(a)) * r
		if game.paint.owner_at(q.x, q.y) == tv and game.geo.inside(q.x, q.y, GameData.PLAYER_R) and r < bd:
			bd = r
			best = q
	return best


## Desvia de obstáculos, das bases dos outros e da borda.
func _steer(mv: Vector2) -> Vector2:
	var L := mv.length()
	if L < 0.01:
		return Vector2.ZERO
	var d := mv / L
	var acc := d
	var pos := _pos2()
	var blockers := []
	for o in game.geo.obs:
		blockers.append([Vector2(o.x, o.z), float(o.s)])
	for q in game.geo.pads:
		if q.k != p.team:
			blockers.append([Vector2(q.x, q.z), float(q.s)])
	for bl in blockers:
		var v: Vector2 = bl[0] - pos
		var dd := maxf(v.length(), 0.001)
		var gap: float = dd - bl[1] - GameData.PLAYER_R
		if gap > 1.6:
			continue
		var fwd := v.dot(d) / dd
		if fwd < -0.1:
			continue
		var wgt := (1.6 - maxf(gap, 0.0)) / 1.6 * 1.5
		var tng := Vector2(-v.y, v.x) / dd
		var sg := 1.0 if tng.dot(d) >= 0.0 else -1.0
		acc += tng * sg * wgt - v / dd * wgt * 0.45
	var ahead := pos + d * 1.25
	if not game.geo.inside(ahead.x, ahead.y, GameData.PLAYER_R):
		acc += -pos.normalized() * 1.3
	return acc.normalized() * L
