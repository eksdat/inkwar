class_name Player
extends CharacterBody3D
## Um jogador (humano ou bot).
## Quem controla o nó (a "autoridade") move o corpo, gasta tinta e decide atirar.
## Energia, respingos e pintura são decididos pelo servidor (ver match.gd).

const STATE_RATE := 30.0

var pid := 0
var team := 0
var is_bot := false
var pname := ""
var app := {}
var wi := 0
var mod := 0
var fin := Color.WHITE
var tank_lv := 1
var w := {}
var cap := 100.0
var speed := GameData.BASE_SPEED

var hp := 100.0
var ink := 100.0
var alive := true
var shield := 0.0
var yaw := 0.0
var aim_point := Vector3.ZERO
var cd := 0.0
var charge := 0.0
var charging := false
var burst_left := 0
var burst_t := 0.0
var rolling := false
var sliding := false
var slide_on_own := false
var climbing := false
## Forma de nado (Shift segurado): o personagem vira uma gota de tinta. Sincronizado pela rede.
var swim_form := false
var swim: SwimForm
var _form := 0.0          # 0 = pessoa, 1 = gota (transição visual)
const CLIMB_SPEED := 4.4
var last_fire := -9.0
var last_hit := -9.0
var recoil := 0.0
var flash := 0.0
var move_mag := 0.0
var brain = null          # BotBrain (só no servidor)
var killer_id := -1
var ko_t := -99.0

var visual: CharacterVisual
var label: Label3D
var game = null           # Match
var _send_t := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_vel := Vector3.ZERO
var _has_net := false
var _noink_t := -9.0
var _net_floor := true


func setup(info: Dictionary, match_node) -> void:
	game = match_node
	pid = int(info.id)
	team = int(info.team)
	is_bot = bool(info.bot)
	pname = str(info.name)
	app = info.app
	wi = int(info.w)
	mod = int(info.mod)
	fin = GameData.FINISHES[int(info.fin)].c
	tank_lv = clampi(int(info.tank), 1, 5)
	w = GameData.weapon_for(wi, mod)
	var T: Dictionary = GameData.TANKS[tank_lv - 1]
	cap = T.cap
	ink = cap
	speed = GameData.BASE_SPEED * float(w.mob) * float(T.mul)
	name = "P%d" % pid
	set_multiplayer_authority(1 if is_bot else pid)

	collision_layer = 2
	collision_mask = 1
	for k in 3:
		if k != team:
			set_collision_mask_value(3 + k, true)
	floor_snap_length = 0.3
	var cs := CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = GameData.PLAYER_R
	cap_shape.height = GameData.PLAYER_H
	cs.shape = cap_shape
	cs.position.y = 0.65
	add_child(cs)

	visual = CharacterVisual.new()
	add_child(visual)
	visual.build(app, team, fin, wi)
	swim = SwimForm.new()
	add_child(swim)
	swim.build(GameData.TEAMS[team].color)
	swim.visible = false
	swim.scale = Vector3.ONE * 0.01

	label = Label3D.new()
	label.text = "%s %s" % [GameData.TEAMS[team].sym, pname]
	label.position.y = 1.75
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 26
	label.outline_size = 8
	label.modulate = GameData.TEAMS[team].color.lerp(Color.WHITE, 0.35)
	label.outline_modulate = Color(0.05, 0.04, 0.07, 0.9)
	UiKit.fonts()
	label.font = UiKit.font_bold
	add_child(label)


func is_local_human() -> bool:
	return not is_bot and pid == multiplayer.get_unique_id()


func head_pos() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


## Boca da arma: a mão fica a ~0,97 m do chão na pose de mira do modelo novo.
func muzzle() -> Vector3:
	var f := forward()
	var right := Vector3(-f.z, 0, f.x)
	return global_position + Vector3(0, 0.97, 0) + f * 0.6 + right * 0.09


func in_own_pad() -> bool:
	return game.geo.pad_at(global_position.x, global_position.z) == team


# ---------------- simulação ----------------

func _physics_process(delta: float) -> void:
	if game == null:
		return
	recoil = maxf(0.0, recoil - delta * 6.0)
	flash = maxf(0.0, flash - delta * 5.0)
	shield = maxf(0.0, shield - delta)
	if is_multiplayer_authority():
		if alive:
			var inp: Dictionary = brain.think(delta) if is_bot and brain else game.local_input(self, delta)
			_simulate(delta, inp)
		_send_t -= delta
		if _send_t <= 0.0 and game.online and (game.phase == "count" or game.phase == "play"):
			_send_t = 1.0 / STATE_RATE
			var flags := (1 if alive else 0) | (2 if rolling else 0) | (4 if charging else 0) | (8 if sliding else 0) | (16 if is_on_floor() else 0) | (32 if swim_form else 0) | (64 if climbing else 0)
			if multiplayer.is_server():
				_st_srv.rpc(global_position, yaw, velocity, flags, ink, charge)
			else:
				_st_up.rpc_id(1, global_position, yaw, velocity, flags, ink, charge)
	elif _has_net:
		var k := 1.0 - exp(-delta * 14.0)
		var target := _net_pos + _net_vel * 0.05
		if global_position.distance_to(target) > 3.0:
			global_position = target
		else:
			global_position = global_position.lerp(target, k)
		yaw = lerp_angle(yaw, _net_yaw, k)
		velocity = _net_vel


## Dono do jogador -> servidor. O servidor confere o movimento, corrige se for impossível
## e repassa para os outros (os clientes não falam direto entre si).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _st_up(pos: Vector3, y: float, vel: Vector3, flags: int, ink_v: float, ch: float) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return
	if game.guard and not game.guard.check_move(self, pos):
		pos = game.guard.last_good(pid)
		vel = Vector3.ZERO
		_correct.rpc_id(get_multiplayer_authority(), pos)
	_apply_state(pos, y, vel, flags, ink_v, ch)
	_st_srv.rpc(pos, y, vel, flags, ink_v, ch)


## Servidor -> todos: estado conferido. O dono ignora (ele mesmo se move).
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _st_srv(pos: Vector3, y: float, vel: Vector3, flags: int, ink_v: float, ch: float) -> void:
	if multiplayer.get_remote_sender_id() != 1 or is_multiplayer_authority():
		return
	_apply_state(pos, y, vel, flags, ink_v, ch)


## Servidor -> dono: movimento recusado, volta para a última posição aceita.
@rpc("any_peer", "call_remote", "reliable")
func _correct(pos: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	global_position = pos
	velocity = Vector3.ZERO


func _apply_state(pos: Vector3, y: float, vel: Vector3, flags: int, ink_v: float, ch: float) -> void:
	_net_pos = pos
	_net_yaw = y
	_net_vel = vel
	_has_net = true
	rolling = (flags & 2) != 0
	charging = (flags & 4) != 0
	sliding = (flags & 8) != 0
	_net_floor = (flags & 16) != 0
	swim_form = (flags & 32) != 0
	climbing = (flags & 64) != 0
	ink = ink_v
	charge = ch


func _simulate(delta: float, inp: Dictionary) -> void:
	var active: bool = game.phase == "play"
	var mv: Vector3 = inp.move if active else Vector3.ZERO
	yaw = inp.yaw
	aim_point = inp.aim
	move_mag = mv.length()
	var own: int = game.paint.owner_at(global_position.x, global_position.z)
	var on_own := own == team + 1
	var on_enemy := own > 0 and not on_own
	# deslize: só rende na tinta do próprio time (rápido e recarrega); fora dela é um agachar lento
	swim_form = active and bool(inp.get("slide", false)) and not charging
	sliding = swim_form and is_on_floor()
	slide_on_own = sliding and on_own
	var sp := speed * (1.2 if on_own else (0.72 if on_enemy else 1.0))
	if sliding:
		sp = speed * (1.9 if on_own else (0.42 if on_enemy else 0.55))
	if w.has("fire_slow") and game.t - last_fire < 0.15:
		sp *= w.fire_slow
	if charging:
		sp *= 0.62
	if Net.cheat_test and not multiplayer.is_server():
		sp *= 3.0
	# escalada: deslizando contra uma parede pintada com a cor do time, sobe por ela
	climbing = active and bool(inp.get("slide", false)) and mv.length() > 0.3 and _wall_is_ours(mv)
	if climbing:
		sliding = true
		slide_on_own = true
		var into := mv.normalized()
		velocity.x = into.x * 1.2
		velocity.z = into.z * 1.2
		velocity.y = CLIMB_SPEED
		var before_c := global_position
		move_and_slide()
		_after_move(delta, inp, active, before_c, true)
		return
	var k := minf(1.0, delta * (14.0 if is_on_floor() else 4.0))
	velocity.x = lerpf(velocity.x, mv.x * sp, k)
	velocity.z = lerpf(velocity.z, mv.z * sp, k)
	if is_on_floor():
		if active and inp.jump:
			velocity.y = GameData.JUMP_SPEED * (1.12 if slide_on_own else 1.0)
	else:
		velocity.y -= GameData.GRAVITY * delta
	var before := global_position
	move_and_slide()
	_after_move(delta, inp, active, before, on_own)


func _after_move(delta: float, inp: Dictionary, active: bool, before: Vector3, on_own: bool) -> void:
	if global_position.y < -6.0:
		global_position = game.spawn_point(team)
		velocity = Vector3.ZERO

	_weapon(delta, active and inp.fire and not sliding, active and inp.sub and not sliding)

	if rolling:
		var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
		ink = maxf(0.0, ink - moved * float(w.roll_cost))
		last_fire = game.t
		if moved > 0.01 and not is_local_human():
			yaw = atan2(global_position.x - before.x, global_position.z - before.z)
	if game.t - last_fire > 0.45 and not charging:
		var rate := (55.0 if slide_on_own else (34.0 if on_own else 11.0)) * cap / 100.0
		ink = minf(cap, ink + rate * delta)


## Há uma parede logo à frente (na direção do movimento) pintada com a cor do time, na altura do joelho?
func _wall_is_ours(mv: Vector3) -> bool:
	if game.geo.shape != "level":
		return false
	var dir := mv.normalized()
	var from := global_position + Vector3(0, 0.45, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (GameData.PLAYER_R + 0.3), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
		return false
	var col = hit.get("collider")
	if col == null or not col.has_meta("block"):
		return false
	var fi: int = game.paint.face_for_hit(int(col.get_meta("block")), hit.normal)
	if fi < 0:
		return false
	var fc: Vector2 = game.paint.face_coords(fi, hit.position)
	return game.paint.wall_owner(fi, fc.x, fc.y) == team + 1


func _weapon(delta: float, fire: bool, sub: bool) -> void:
	cd -= delta
	var kind: String = w.kind
	if sub and ink >= cap * GameData.BOMB.cost_pct:
		ink -= cap * GameData.BOMB.cost_pct
		last_fire = game.t
		_fire_bomb()
	elif sub:
		_no_ink()
	match kind:
		"charge":
			if fire:
				if ink < w.cost * 0.4:
					if charging:
						_fire_charge()
					else:
						_no_ink()
					return
				charging = true
				charge = minf(1.0, charge + delta / float(w.charge_t))
				last_fire = game.t
			elif charging:
				_fire_charge()
		"burst":
			if burst_left > 0:
				burst_t -= delta
				if burst_t <= 0.0:
					if not _spend(w.cost):
						burst_left = 0
						return
					_fire_pellets()
					burst_left -= 1
					burst_t = w.burst_gap
				return
			if fire and cd <= 0.0:
				if ink < w.cost:
					_no_ink()
					return
				burst_left = int(w.burst)
				burst_t = 0.0
				cd = 1.0 / float(w.rate)
		"roll":
			rolling = false
			if fire:
				if move_mag > 0.25:
					if ink > 1.0:
						rolling = true
					else:
						_no_ink()
				elif cd <= 0.0 and _spend(w.cost):
					_fire_pellets()
					cd = 1.0 / float(w.rate)
		_:
			if fire and cd <= 0.0 and _spend(w.cost):
				cd = 1.0 / float(w.rate)
				if kind == "lob":
					_fire_lob()
				else:
					_fire_pellets()


func _spend(c: float) -> bool:
	if ink < c:
		_no_ink()
		return false
	ink -= c
	last_fire = game.t
	return true


func _no_ink() -> void:
	if is_local_human() and game.t - _noink_t > 2.2:
		_noink_t = game.t
		game.toast("Sem tinta! Deslize na sua cor para encher o tanque.")
		Sfx.play("empty")


## Direção da mira com um desvio horizontal (a) e vertical (b).
func _aim_dir(a: float, b := 0.0) -> Vector3:
	var m := muzzle()
	var d := aim_point - m
	if d.length() < 0.5 or Vector2(d.x, d.z).normalized().dot(Vector2(forward().x, forward().z)) < 0.2:
		d = forward() * 6.0 + Vector3(0, -0.3, 0)
	d = d.normalized()
	d = d.rotated(Vector3.UP, a)
	if b != 0.0:
		var side := d.cross(Vector3.UP).normalized()
		if side.length() > 0.1:
			d = d.rotated(side, b)
	return d


func _fire_pellets() -> void:
	var n := int(w.pellets)
	var specs := PackedFloat32Array()
	var m := muzzle()
	var spread: float = w.spread
	for i in n:
		var a := 0.0
		var rng: float = w.range
		if w.get("line", false):
			a = randf_range(-spread, spread) * 0.5
			rng *= 0.38 + 0.62 * (float(i) / maxf(1.0, n - 1))
		elif n > 1:
			a = -spread / 2.0 + spread * i / (n - 1) + randf_range(-0.05, 0.05)
			rng *= randf_range(0.85, 1.0)
		else:
			a = randf_range(-spread, spread) * 0.5
			rng *= randf_range(0.92, 1.02)
		var d := _aim_dir(a, randf_range(-0.02, 0.02))
		var v: Vector3 = d * float(w.speed)
		specs.append_array([0, game.slot_of(pid), team, m.x, m.y, m.z, v.x, v.y, v.z, rng / float(w.speed), w.dmg, w.splat, w.trail, GameData.TRAIL_R, 0])
	recoil = 1.0
	if Net.cheat_test and not multiplayer.is_server():
		for j in range(0, specs.size(), ProjectileSystem.N):
			specs[j + 10] = 999.0
			specs[j + 11] = 4.0
		game.fire_local(self, specs)  # dobra a cadência
	game.fire_local(self, specs)
	if is_local_human():
		Sfx.play("shoot", -6.0, randf_range(0.9, 1.1), 0.06)


func _fire_charge() -> void:
	var c := maxf(0.2, charge)
	charge = 0.0
	charging = false
	if not _spend(float(w.cost) * (0.4 + 0.6 * c)):
		return
	var m := muzzle()
	var v := _aim_dir(0.0) * float(w.speed)
	var rng: float = float(w.range) * (0.45 + 0.55 * c)
	var specs := PackedFloat32Array([0, game.slot_of(pid), team, m.x, m.y, m.z, v.x, v.y, v.z, rng / float(w.speed), round(35.0 + 65.0 * c), w.splat, w.trail, GameData.TRAIL_R_CHARGE if c > 0.95 else GameData.TRAIL_R, 0])
	recoil = 1.4
	game.fire_local(self, specs)
	if is_local_human():
		Sfx.play("shoot", -3.0, 0.8)


func _fire_lob() -> void:
	var m := muzzle()
	var flat := Vector2(aim_point.x - global_position.x, aim_point.z - global_position.z)
	var d := clampf(flat.length(), 2.0, float(w.range))
	var dir2 := flat.normalized() if flat.length() > 0.1 else Vector2(forward().x, forward().z)
	var tx := global_position.x + dir2.x * d
	var tz := global_position.z + dir2.y * d
	var dur := maxf(0.3, d / float(w.speed))
	var ty: float = game.paint.surface_height(tx, tz)
	var specs := PackedFloat32Array([1, game.slot_of(pid), team, m.x, m.y, m.z, tx, ty, tz, dur, w.dmg, w.splat, 0, 0, 0])
	recoil = 1.2
	game.fire_local(self, specs)
	if is_local_human():
		Sfx.play("lob", -4.0)


func _fire_bomb() -> void:
	var m := muzzle()
	var d := _aim_dir(0.0)
	var v := d * float(GameData.BOMB.speed) + Vector3(0, GameData.BOMB.up, 0)
	var specs := PackedFloat32Array([2, game.slot_of(pid), team, m.x, m.y, m.z, v.x, v.y, v.z, GameData.BOMB.fuse, GameData.BOMB.dmg, GameData.BOMB.radius, 0, 0, 0])
	recoil = 1.2
	game.fire_local(self, specs)
	if is_local_human():
		Sfx.play("lob", -2.0, 0.8)


# ---------------- eventos vindos do servidor ----------------

func knock_out(by: int) -> void:
	alive = false
	killer_id = by
	ko_t = game.t
	charging = false
	rolling = false
	burst_left = 0
	velocity = Vector3.ZERO
	visual.visible = false
	label.visible = false
	swim_form = false
	_form = 0.0
	swim.visible = false
	swim.clear_ripples()
	collision_layer = 0


func respawn_at(pos: Vector3) -> void:
	global_position = pos
	_net_pos = pos
	velocity = Vector3.ZERO
	alive = true
	hp = 100.0
	ink = cap
	charge = 0.0
	shield = GameData.SPAWN_SHIELD
	yaw = atan2(-pos.x, -pos.z)
	visual.visible = true
	label.visible = true
	collision_layer = 2


func _process(delta: float) -> void:
	if visual == null:
		return
	visual.rotation.y = yaw
	var hs := Vector2(velocity.x, velocity.z).length()
	var floor_now := is_on_floor() if is_multiplayer_authority() else _net_floor
	var head := global_position + Vector3(0, 1.0, 0)
	var flat := Vector2(aim_point.x - head.x, aim_point.z - head.z).length()
	var pitch := atan2(aim_point.y - head.y, maxf(flat, 0.5)) if alive else 0.0
	visual.set_motion(velocity, floor_now, sliding, pitch)
	visual.animate(delta, hs, recoil, ink / cap, rolling, charge if charging else 0.0, shield > 0.0, flash)
	_update_swim(delta, hs)
	if label:
		var near: bool = game.me == null or global_position.distance_to(game.me.global_position) < 20.0
		label.visible = alive and near and Save.data.settings.names and not is_local_human() and not _hidden_from_me()


## Nadando na própria tinta, quem é de outro time não vê a gota nem o nome; em movimento, só as ondinhas.
func _hidden_from_me() -> bool:
	if not swim_form or climbing or game.me == null or game.me.team == team:
		return false
	return game.paint.owner_at(global_position.x, global_position.z) == team + 1


func _update_swim(delta: float, hs: float) -> void:
	var want := 1.0 if (swim_form and alive) else 0.0
	var was := _form
	_form = move_toward(_form, want, delta * 9.0)
	if alive and (was < 0.5) != (_form < 0.5):
		# mergulho ou saída: respingo e som (só para quem está perto)
		if game.me == null or global_position.distance_to(game.me.global_position) < 22.0:
			game.fx.burst(global_position + Vector3(0, 0.25, 0), GameData.TEAMS[team].color, 8, 2.2, 2.6)
			if is_local_human():
				Sfx.play("splat", -12.0, 1.5 if _form >= 0.5 else 1.15, 0.05)
	visual.position.y = 0.0
	visual.scale = Vector3.ONE * maxf(0.001, 1.0 - _form)
	visual.visible = alive and _form < 0.98
	var own_here: bool = game.paint.owner_at(global_position.x, global_position.z) == team + 1
	var hide_body := _hidden_from_me()
	swim.visible = alive and _form > 0.02
	swim.scale = Vector3.ONE * maxf(0.001, _form)
	swim.rotation.y = yaw
	swim.body.visible = not hide_body
	swim.eyes.visible = not hide_body
	for c in swim.get_children():
		if c != swim.body and c != swim.eyes and c is MeshInstance3D:
			(c as MeshInstance3D).visible = not hide_body
	if swim.visible:
		var gy: float = game.paint.surface_height(global_position.x, global_position.z)
		swim.animate(delta, hs, own_here and not climbing, climbing, own_here and swim_form and not climbing, get_parent(), gy)
