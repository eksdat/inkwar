class_name Match
extends Node3D
## Uma partida. Monta a arena, os jogadores, a câmera e o HUD.
## O servidor controla o relógio, os acertos, a tinta, os respingos e o resultado,
## e avisa os outros computadores por RPC. No solo, o próprio jogo é o servidor.

signal finished(results: Dictionary)

const COUNT_TIME := 3.2

var cfg := {}
var roster: Array = []
var info := {}            # pid -> dados do roster
var geo: ArenaGeo
var arena: Arena
var paint: PaintLayer
var proj: ProjectileSystem
var fx: Fx
var drips: InkDrips
## Guarda do servidor (só existe no servidor): confere movimento e tiros dos clientes.
var guard: NetGuard
## Ordem dos jogadores na partida (igual em todas as máquinas). Os tiros viajam com o número da vaga,
## não com o id de rede: ids de rede passam de 16 milhões e perdem precisão num float de 32 bits.
var _slots: Array = []


func slot_of(pid: int) -> int:
	return _slots.find(pid)


func pid_of_slot(slot: int) -> int:
	return _slots[slot] if slot >= 0 and slot < _slots.size() else -1
var _left_early := 0
var hud = null            # Hud
var rig = null            # CameraRig
var players := {}         # pid -> Player
var me: Player = null
var online := false

var phase := "wait"
var t := 0.0
var left := 180.0
var dur := 180.0
var diff := 1
var count_t := 0.0

var stats := {}
var _stamps := PackedFloat32Array()
var _wstamps := PackedFloat32Array()
var _drips_q := PackedFloat32Array()
var _ready_peers := {}
var _wait_t := 0.0
var _clock_t := 0.0
var _hp_t := 0.0
var _resp := {}
var _hit_by := {}
var _agg := {}
var _roll := {}
var _end_t := 0.0
var _sent := false
var _last_cd := 99


func setup(r: Array, c: Dictionary) -> void:
	name = "Match"
	roster = r
	cfg = c
	dur = float(c.dur)
	left = dur
	diff = int(c.diff)
	online = Net.online
	seed(int(c.get("seed", 0)) + multiplayer.get_unique_id())
	var map_def: Dictionary = GameData.MAPS[int(c.map)]
	paint = PaintLayer.new()
	paint.name = "Paint"
	add_child(paint)
	arena = Arena.new()
	arena.name = "Arena"
	add_child(arena)
	arena.build(map_def, paint, int(Save.data.settings.quality), bool(Save.data.settings.tex))
	geo = arena.geo
	arena.ground_mat.set_shader_parameter("paint_tex", paint.tex)
	proj = ProjectileSystem.new()
	proj.name = "Shots"
	proj.game = self
	add_child(proj)
	if multiplayer.is_server():
		guard = NetGuard.new(self)
	drips = InkDrips.new()
	drips.game = self
	add_child(drips)
	fx = Fx.new()
	fx.name = "Fx"
	add_child(fx)
	var holder := Node3D.new()
	holder.name = "Players"
	add_child(holder)
	var slot := [0, 0, 0]
	for inf in roster:
		_slots.append(int(inf.pid) if inf.has("pid") else 0)
		var p := Player.new()
		p.setup(inf, self)
		holder.add_child(p)
		p.global_position = spawn_point(p.team, slot[p.team])
		slot[p.team] += 1
		p.yaw = atan2(-p.global_position.x, -p.global_position.z)
		players[p.pid] = p
		_slots[_slots.size() - 1] = p.pid
		info[p.pid] = inf
		stats[p.pid] = {"paint": 0, "rec": 0, "spl": 0, "ast": 0, "def": 0, "out": 0}
		_hit_by[p.pid] = {}
		if p.is_bot and multiplayer.is_server():
			p.brain = BotBrain.new(p, self)
	if multiplayer.is_server() and geo.shape == "level":
		_bake_nav()
	me = players.get(multiplayer.get_unique_id())
	if me:
		rig = CameraRig.new()
		rig.name = "Rig"
		add_child(rig)
		rig.setup(me, self)
		hud = Hud.new()
		hud.name = "Hud"
		add_child(hud)
		hud.setup(self)
	else:
		var cam := Camera3D.new()
		cam.position = Vector3(0, 32, 22)
		add_child(cam)
		cam.look_at(Vector3.ZERO)
		cam.current = true
	Net.peer_left.connect(_on_peer_left)
	if multiplayer.is_server():
		_ready_peers[1] = true
	else:
		_client_ready.rpc_id(1)


var nav_map := RID()


## Malha de navegação dos bots (só no servidor): calculada das colisões do mapa ao começar a partida.
func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.5
	nm.agent_height = 1.5
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 34.0
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, arena)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	var reg := NavigationRegion3D.new()
	reg.navigation_mesh = nm
	add_child(reg)
	nav_map = get_world_3d().navigation_map


func is_server() -> bool:
	return multiplayer.is_server()


func team_of(pid: int) -> int:
	var p = players.get(pid)
	return p.team if p else -1


func spawn_point(team: int, slot := -1) -> Vector3:
	var pad: Dictionary = geo.pads[team]
	var a: float
	var r: float
	if slot >= 0:
		a = slot * TAU / 4.0 + 0.4
		r = 0.85
	else:
		a = randf() * TAU
		r = randf() * 0.9
	return Vector3(pad.x + cos(a) * r, float(pad.get("y", 0.0)) + 0.05, pad.z + sin(a) * r)


# ---------------- entrada do jogador local ----------------

func local_input(p: Player, _delta: float) -> Dictionary:
	var blocked: bool = hud == null or hud.blocks_input()
	var mv := Vector2.ZERO
	if not blocked:
		mv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw: float = rig.yaw
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var rt := Vector3(-cos(yaw), 0, sin(yaw))
	var move := rt * mv.x + f * (-mv.y)
	if move.length() > 1.0:
		move = move.normalized()
	var can_shoot := not blocked and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.get_connected_joypads().size() > 0)
	return {
		"move": move, "yaw": yaw, "aim": rig.aim_point(),
		"fire": can_shoot and Input.is_action_pressed("fire"),
		"sub": can_shoot and Input.is_action_just_pressed("sub"),
		"jump": not blocked and Input.is_action_just_pressed("jump"),
		"slide": not blocked and Input.is_action_pressed("slide"),
	}


# ---------------- relógio e fases ----------------

func _physics_process(delta: float) -> void:
	t += delta
	if phase == "count":
		count_t -= delta
		var n := ceili(count_t)
		if n != _last_cd and n >= 1 and n <= 3:
			_last_cd = n
			if hud:
				hud.big(str(n), Color.WHITE, 0.9)
			Sfx.play("tick")
	elif phase == "play":
		left = maxf(0.0, left - delta)
		if hud:
			var n2 := ceili(left)
			if n2 <= 5 and n2 >= 1 and n2 != _last_cd:
				_last_cd = n2
				Sfx.play("tick")
			if left <= 30.0 and not _warned.has(30):
				_warned[30] = true
				hud.big("30 segundos!", UiKit.ACCENT, 1.2)
			if n2 <= 10 and n2 >= 1 and not _warned.has(100 + n2):
				_warned[100 + n2] = true
				hud.big(str(n2), UiKit.ACCENT, 0.8)
	if multiplayer.is_server():
		_server_tick(delta)


var _warned := {}


func _server_tick(delta: float) -> void:
	match phase:
		"wait":
			_wait_t += delta
			var all_in := true
			for pid in players:
				var p: Player = players[pid]
				if not p.is_bot and not _ready_peers.has(pid):
					all_in = false
			if all_in or _wait_t > 8.0:
				_set_phase.rpc("count", dur)
		"count":
			if count_t <= 0.0:
				_set_phase.rpc("play", dur)
		"play":
			_clock_t -= delta
			if _clock_t <= 0.0 and online:
				_clock_t = 1.0
				_sync_clock.rpc(left)
			_server_rolls(delta)
			_server_life(delta)
			if left <= 0.0:
				_set_phase.rpc("end", 0.0)
		"end":
			_end_t += delta
			if _end_t > 2.3 and not _sent:
				_send_results()
	_flush_stamps()


@rpc("any_peer", "call_remote", "reliable")
func _client_ready() -> void:
	_ready_peers[multiplayer.get_remote_sender_id()] = true


@rpc("authority", "call_local", "reliable")
func _set_phase(ph: String, l: float) -> void:
	phase = ph
	left = l
	match ph:
		"count":
			count_t = COUNT_TIME
			_last_cd = 99
			if hud and me:
				hud.big("Prontos?", GameData.TEAMS[me.team].color, 1.4)
		"play":
			_last_cd = 99
			if hud:
				hud.big("Já!", UiKit.ACCENT, 0.9)
			Sfx.play("go")
		"end":
			if hud:
				hud.big("Acabou!", UiKit.LIGHT, 2.4)
			proj.clear()
			Sfx.play("go", 0.0, 0.8)


@rpc("authority", "call_remote", "unreliable")
func _sync_clock(l: float) -> void:
	if phase == "play":
		left = l


# ---------------- tiros ----------------

func fire_local(_p: Player, specs: PackedFloat32Array) -> void:
	proj.spawn(specs)
	if online:
		if multiplayer.is_server():
			_fire_srv.rpc(specs)
		else:
			_fire_up.rpc_id(1, specs)


## Cliente -> servidor: o servidor refaz o tiro com os números da arma, limita a cadência,
## compensa o atraso do atirador e só então repassa para os outros.
@rpc("any_peer", "call_remote", "reliable", 1)
func _fire_up(specs: PackedFloat32Array) -> void:
	if not multiplayer.is_server() or specs.size() < ProjectileSystem.N:
		return
	var p = players.get(pid_of_slot(int(specs[1])))
	if p == null:
		return
	var sender := multiplayer.get_remote_sender_id()
	if p.get_multiplayer_authority() != sender:
		return
	var clean: PackedFloat32Array = guard.sanitize_fire(p, specs, sender) if guard else specs
	if clean.is_empty():
		return
	p.recoil = 1.0
	proj.spawn(clean, guard.lead_for(sender) if guard else 0.0)
	_fire_srv.rpc(clean)


## Servidor -> todos: desenha o tiro dos outros (quem atirou já desenhou o seu na hora).
@rpc("any_peer", "call_remote", "reliable", 1)
func _fire_srv(specs: PackedFloat32Array) -> void:
	if multiplayer.get_remote_sender_id() != 1 or specs.size() < ProjectileSystem.N:
		return
	var p = players.get(pid_of_slot(int(specs[1])))
	if p == null or p.is_multiplayer_authority():
		return
	p.recoil = 1.0
	proj.spawn(specs)


## Jogador mais próximo atingido no segmento a-b (de outro time).
func player_on_segment(a: Vector3, b: Vector3, team: int, r: float):
	var best = null
	var bd := INF
	var ab := b - a
	var l2 := ab.length_squared()
	for pid in players:
		var p: Player = players[pid]
		if not p.alive or p.team == team:
			continue
		var c := p.global_position + Vector3(0, 0.65, 0)
		var tt := 0.0 if l2 < 0.000001 else clampf((c - a).dot(ab) / l2, 0.0, 1.0)
		var q := a + ab * tt
		var dxz := Vector2(q.x - c.x, q.z - c.z).length()
		var dy := absf(q.y - c.y)
		if dxz < r and dy < 0.75:
			var d := a.distance_to(q)
			if d < bd:
				bd = d
				best = p
	return best


# ---------------- tinta ----------------

## y = altura em que a tinta bateu (NAN = a superfície embaixo do ponto).
var stamps_sent := 0  # contagem para medir o tráfego de tinta nos testes


func queue_stamp(x: float, z: float, r: float, team: int, pid: int, y := NAN) -> void:
	stamps_sent += 1
	# a vaga do jogador, não o id de rede (que perde precisão num float de 32 bits)
	_stamps.append_array(PackedFloat32Array([x, z, r * GameData.PAINT_MUL, team, slot_of(pid), y]))


## Mancha de tinta no chão. Com "dir" (direção horizontal do tiro), as gotas espirram para a frente
## e deixam um risco, como tinta que chega com velocidade. Perto da borda de cima de um bloco,
## parte da tinta escorre pela lateral.
func queue_splat(x: float, z: float, r: float, team: int, pid: int, y := NAN, dir := Vector2.ZERO) -> void:
	queue_stamp(x, z, r, team, pid, y)
	if dir.length() > 0.1:
		var base := dir.angle()
		for i in 3:
			var a := base + randf_range(-0.65, 0.65)
			var d := r * randf_range(0.7, 1.5)
			queue_stamp(x + cos(a) * d, z + sin(a) * d, r * randf_range(0.22, 0.4), team, pid, y)
		# risco na direção do tiro
		var u := dir.normalized()
		queue_stamp(x + u.x * r * 1.25, z + u.y * r * 1.25, r * 0.38, team, pid, y)
		queue_stamp(x + u.x * r * 1.8, z + u.y * r * 1.8, r * 0.24, team, pid, y)
	else:
		for i in 3:
			var a := randf() * TAU
			var d := r * randf_range(0.55, 1.1)
			queue_stamp(x + cos(a) * d, z + sin(a) * d, r * randf_range(0.25, 0.45), team, pid, y)
	if not is_nan(y) and y > 0.45:
		_edge_drips(x, z, r * GameData.PAINT_MUL, team, pid)


## Tinta que caiu perto da borda de cima de um bloco escorre pela lateral (até 2 escorridos).
func _edge_drips(x: float, z: float, reach: float, team: int, pid: int) -> void:
	var bi: int = geo.block_at(x, z)
	if bi < 0:
		return
	var n := 0
	for side in 4:
		var fi: int = paint.face_of.get("%d:%d" % [bi, side], -1)
		if fi < 0:
			continue
		var f: Dictionary = paint.faces[fi]
		var rel := Vector2(x, z) - (f.c as Vector2)
		var dn := rel.dot(f.n)  # 0 na borda, negativo para dentro do topo
		if dn < -reach * 0.9:
			continue
		var sx := clampf(rel.dot(f.t) + randf_range(-0.4, 0.4) * reach, -f.w * 0.5 + 0.08, f.w * 0.5 - 0.08)
		var top: float = f.h - 0.04
		queue_drip(fi, sx, top, randf_range(0.05, 0.09), randf_range(0.35, 1.3) * minf(1.0, top), team, pid)
		n += 1
		if n >= 2:
			return


## Escorrido numa parede (servidor). Se chegar ao chão, deixa uma poça pequena lá embaixo.
func queue_drip(fi: int, s: float, y_top: float, w: float, length: float, team: int, pid: int) -> void:
	if fi < 0 or y_top < 0.15:
		return
	length = clampf(length, 0.1, y_top - 0.02)
	_drips_q.append_array(PackedFloat32Array([fi, s, y_top, w, length, team]))
	if length >= y_top - 0.08:
		drips.schedule_puddle(fi, s, y_top, length, team, pid)


## Tinta numa parede (lado fi do atlas), em coordenadas da parede: s ao longo, y de altura.
func queue_wall(fi: int, s: float, y: float, r: float, team: int, pid := -1) -> void:
	if fi < 0:
		return
	r *= GameData.PAINT_MUL
	# a tinta que bate na parede escorre um pouco para baixo
	if randf() < 0.85:
		queue_drip(fi, s + randf_range(-0.3, 0.3) * r, y - r * 0.2, clampf(r * 0.16, 0.045, 0.09), randf_range(0.35, 1.5), team, pid)
	_wstamps.append_array(PackedFloat32Array([fi, s, y, r, team]))
	for i in 2:
		var a := randf() * TAU
		var d := r * randf_range(0.5, 1.0)
		_wstamps.append_array(PackedFloat32Array([fi, s + cos(a) * d, y + sin(a) * d - r * 0.3, r * randf_range(0.3, 0.5), team]))


func _flush_stamps() -> void:
	if not _stamps.is_empty():
		var data := _stamps
		_stamps = PackedFloat32Array()
		# o servidor aplica a mesma versão compactada que manda aos clientes, então todos pintam igual
		var packed := _pack_stamps(data)
		_apply_stamps(packed, data)
		_paint_batch.rpc(packed)
	if not _wstamps.is_empty():
		var wd := _wstamps
		_wstamps = PackedFloat32Array()
		_wall_batch.rpc(wd)
	if not _drips_q.is_empty():
		var dd := _drips_q
		_drips_q = PackedFloat32Array()
		_drip_batch.rpc(dd)


## Gotas de tinta em 8 bytes cada (antes eram 24): x, z e altura em centímetros (int16),
## raio em unidades de 2 cm (uint8) e time (uint8). O jogador que pintou não viaja: só o servidor
## precisa dele, para a pontuação. Sem altura conhecida, a altura vai como -32768.
const STAMP_BYTES := 8


static func _pack_stamps(data: PackedFloat32Array) -> PackedByteArray:
	var n := data.size() / 6
	var out := PackedByteArray()
	out.resize(n * STAMP_BYTES)
	for i in n:
		var o := i * STAMP_BYTES
		var y: float = data[i * 6 + 5]
		out.encode_s16(o, clampi(roundi(data[i * 6] * 100.0), -32767, 32767))
		out.encode_s16(o + 2, clampi(roundi(data[i * 6 + 1] * 100.0), -32767, 32767))
		out.encode_s16(o + 4, -32768 if is_nan(y) else clampi(roundi(y * 100.0), -32767, 32767))
		out.encode_u8(o + 6, clampi(roundi(data[i * 6 + 2] * 50.0), 1, 255))
		out.encode_u8(o + 7, clampi(int(data[i * 6 + 3]), 0, 2))
	return out


## Aplica as gotas. "raw" (só no servidor) traz os dados originais, de onde sai quem pintou.
func _apply_stamps(packed: PackedByteArray, raw: PackedFloat32Array) -> void:
	var n := packed.size() / STAMP_BYTES
	for i in n:
		var o := i * STAMP_BYTES
		var yi := packed.decode_s16(o + 4)
		var y: float = NAN if yi == -32768 else yi / 100.0
		var res := paint.stamp(packed.decode_s16(o) / 100.0, packed.decode_s16(o + 2) / 100.0, packed.decode_u8(o + 6) / 50.0, packed.decode_u8(o + 7), y)
		if raw.size() >= (i + 1) * 6:
			var st = stats.get(pid_of_slot(int(raw[i * 6 + 4])))
			if st:
				st.paint += res.x
				st.rec += res.y


@rpc("authority", "call_remote", "reliable", 2)
func _paint_batch(packed: PackedByteArray) -> void:
	_apply_stamps(packed, PackedFloat32Array())


@rpc("authority", "call_local", "reliable", 2)
func _drip_batch(data: PackedFloat32Array) -> void:
	drips.add_batch(data)


@rpc("authority", "call_local", "reliable", 2)
func _wall_batch(data: PackedFloat32Array) -> void:
	var i := 0
	while i + 5 <= data.size():
		paint.wall_stamp(int(data[i]), data[i + 1], data[i + 2], data[i + 3], int(data[i + 4]))
		i += 5


# ---------------- dano e respingos (servidor) ----------------

func hurt(v: Player, dmg: float, src_pid: int) -> void:
	if phase != "play" or not v.alive or v.shield > 0.0 or v.in_own_pad():
		return
	var src_team := team_of(src_pid)
	if src_team < 0 or src_team == v.team:
		return
	v.hp -= dmg
	v.last_hit = t
	_hit_by[v.pid][src_pid] = t
	_agg[src_pid] = {"t": t, "victim": v.pid, "team": v.team}
	_on_hit.rpc(v.pid, src_pid)
	if v.hp <= 0.0:
		_knockout(v, src_pid)


func area_damage(center: Vector3, radius: float, dmg: float, team: int, src_pid: int) -> void:
	for pid in players:
		var p: Player = players[pid]
		if not p.alive or p.team == team:
			continue
		var d := Vector2(p.global_position.x - center.x, p.global_position.z - center.z).length()
		if d < radius and absf(p.global_position.y - center.y) < 2.0:
			hurt(p, dmg * (1.0 - 0.5 * d / radius), src_pid)


func _knockout(v: Player, src_pid: int) -> void:
	var src: Player = players[src_pid]
	stats[v.pid].out += 1
	stats[src_pid].spl += 1
	var ag = _agg.get(v.pid)
	if ag and ag.team == src.team and ag.victim != src_pid and t - ag.t < 3.0:
		stats[src_pid]["def"] += 1
	for id in _hit_by[v.pid]:
		if id != src_pid and team_of(id) == src.team and t - _hit_by[v.pid][id] < 4.0:
			stats[id].ast += 1
	_hit_by[v.pid].clear()
	queue_splat(v.global_position.x, v.global_position.z, 0.85, src.team, src_pid, v.global_position.y)
	_resp[v.pid] = GameData.RESPAWN_TIME
	_on_knockout.rpc(v.pid, src_pid)


func _server_life(delta: float) -> void:
	for pid in _resp.keys():
		_resp[pid] -= delta
		if _resp[pid] <= 0.0:
			_resp.erase(pid)
			var p: Player = players.get(pid)
			if p:
				_on_respawn.rpc(pid, spawn_point(p.team))
	for pid in players:
		var p: Player = players[pid]
		if p.alive and t - p.last_hit > 2.5:
			p.hp = minf(100.0, p.hp + 28.0 * delta)
	_hp_t -= delta
	if _hp_t <= 0.0 and online:
		_hp_t = 0.1
		var arr := PackedInt32Array()
		for pid in players:
			arr.append(pid)
			arr.append(int(ceil(players[pid].hp)))
		_sync_hp.rpc(arr)


func _server_rolls(delta: float) -> void:
	for pid in players:
		var p: Player = players[pid]
		var r: Dictionary = _roll.get(pid, {"acc": 0.0, "tick": 0.0, "last": p.global_position})
		if p.alive and p.rolling and p.w.kind == "roll":
			var moved := Vector2(p.global_position.x - r.last.x, p.global_position.z - r.last.z).length()
			r.acc += moved
			var fwd := p.forward()
			var front := p.global_position + fwd * 0.3
			if r.acc >= 0.17:
				r.acc = 0.0
				queue_stamp(front.x, front.z, p.w.roll_w, p.team, pid, p.global_position.y)
			r.tick -= delta
			if r.tick <= 0.0:
				r.tick = 0.3
				for oid in players:
					var e: Player = players[oid]
					if e.team != p.team and e.alive and Vector2(e.global_position.x - front.x, e.global_position.z - front.z).length() < GameData.PLAYER_R + p.w.roll_w * 0.85:
						hurt(e, p.w.roll_dmg, pid)
		r.last = p.global_position
		_roll[pid] = r


@rpc("authority", "call_local", "reliable")
func _on_hit(vid: int, sid: int) -> void:
	var v: Player = players.get(vid)
	var s: Player = players.get(sid)
	if v == null or s == null:
		return
	v.flash = 1.0
	if v == me:
		if hud:
			hud.hurt_flash(GameData.TEAMS[s.team].color)
		if rig:
			rig.shake = minf(9.0, rig.shake + 4.0)
		Sfx.play("hit", -2.0, 1.0, 0.08)
	if s == me and hud:
		hud.hitmark()
		Sfx.play("mark", -4.0, 1.0, 0.05)


@rpc("authority", "call_remote", "unreliable")
func _sync_hp(arr: PackedInt32Array) -> void:
	var i := 0
	while i + 1 < arr.size():
		var p = players.get(arr[i])
		if p:
			p.hp = float(arr[i + 1])
		i += 2


@rpc("authority", "call_local", "reliable")
func _on_knockout(vid: int, kid: int) -> void:
	var v: Player = players.get(vid)
	var k: Player = players.get(kid)
	if v == null or k == null:
		return
	v.hp = 0.0
	v.knock_out(kid)
	fx.burst(v.global_position + Vector3(0, 0.6, 0), GameData.TEAMS[k.team].color, 26, 4.5, 5.0)
	if hud and k == me and v != me:
		hud.feed("Você respingou [color=#%s]%s %s[/color]" % [GameData.team_hex(v.team), GameData.TEAMS[v.team].sym, v.pname])
	elif hud and v == me:
		hud.feed("[color=#%s]%s %s[/color] te respingou" % [GameData.team_hex(k.team), GameData.TEAMS[k.team].sym, k.pname])
	if v == me:
		Sfx.play("out")
	elif k == me:
		Sfx.play("ko")
	else:
		sound_at("splat", v.global_position)


@rpc("authority", "call_local", "reliable")
func _on_respawn(pid: int, pos: Vector3) -> void:
	var p: Player = players.get(pid)
	if p == null:
		return
	p.respawn_at(pos)
	if guard:
		guard.reset(pid, pos)
	fx.ring(pos, GameData.TEAMS[p.team].color)


func _on_peer_left(id: int) -> void:
	if multiplayer.is_server() and players.has(id):
		_to_bot.rpc(id)


@rpc("authority", "call_local", "reliable")
func _to_bot(pid: int) -> void:
	var p: Player = players.get(pid)
	if p == null:
		return
	p.is_bot = true
	p.set_multiplayer_authority(1)
	if multiplayer.is_server():
		p.brain = BotBrain.new(p, self)
		_left_early += 1
	if hud:
		hud.feed("%s saiu. Um bot entrou no lugar." % p.pname)


# ---------------- utilidades ----------------

func los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func toast(msg: String) -> void:
	if hud:
		hud.toast(msg)


func sound_at(sname: String, pos: Vector3) -> void:
	if me == null:
		return
	var d := me.global_position.distance_to(pos)
	if d < 18.0:
		Sfx.play(sname, -4.0 - d * 0.8, randf_range(0.9, 1.1), 0.05)


func shake_at(pos: Vector3, amount: float) -> void:
	if rig and me and me.global_position.distance_to(pos) < 6.0:
		rig.shake = minf(9.0, rig.shake + amount)


# ---------------- fim ----------------

func _send_results() -> void:
	_sent = true
	var rows := []
	for pid in players:
		var p: Player = players[pid]
		var st: Dictionary = stats[pid]
		var mvp: float = Scoring.mvp_score(st)
		var mer: float = Scoring.merit_score(st)
		rows.append({"pid": pid, "name": p.pname, "team": p.team, "bot": p.is_bot, "w": p.wi,
			"fin": int(info[pid].fin), "app": p.app, "paint": st.paint, "rec": st.rec, "spl": st.spl,
			"ast": st.ast, "def": st["def"], "out": st.out, "mvp": mvp, "mer": mer})
	var awards := Scoring.pick_awards(rows)
	var res := {"counts": paint.counts.duplicate(), "total": paint.total, "rows": rows, "map": int(cfg.map),
		"mvp": awards.mvp, "mer": awards.mer}
	Net.match_finished()
	_write_telemetry(res)
	_finish.rpc(res)


## Telemetria do servidor: uma linha JSON por partida em user://telemetry/partidas.jsonl.
## Sem nomes, IPs ou contas: só números da partida, para balancear mapas e armas.
func _write_telemetry(res: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var weapons := {}
	var humans := 0
	for row in res.rows:
		var wn: String = GameData.WEAPONS[int(row.w)].id
		weapons[wn] = int(weapons.get(wn, 0)) + 1
		if not bool(row.bot):
			humans += 1
	var counts: Array = res.counts
	var best := 0
	for k in 3:
		if counts[k] > counts[best]:
			best = k
	var line := {
		"v": str(ProjectSettings.get_setting("application/config/version", "")),
		"t": int(Time.get_unix_time_from_system()),
		"map": GameData.MAPS[int(cfg.map)].name, "dur": dur, "online": online,
		"humans": humans, "bots": res.rows.size() - humans, "left_early": _left_early,
		"counts": counts, "total": res.total, "winner": best, "weapons": weapons,
		"move_corrections": guard.corrections if guard else 0,
		"shots_rejected": guard.shots_rejected if guard else 0,
		"shots_accepted": guard.shots_accepted if guard else 0,
		"rtt_ms_avg": snappedf(guard.avg_rtt_ms(), 0.1) if guard else 0.0,
	}
	DirAccess.make_dir_recursive_absolute("user://telemetry")
	var path := "user://telemetry/partidas.jsonl"
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify(line))
		f.close()
	if Net.dedicated:
		print("[InkWar] Telemetria: %s" % JSON.stringify(line))


@rpc("authority", "call_local", "reliable")
func _finish(res: Dictionary) -> void:
	if hud:
		hud.release_mouse()
	finished.emit(res)


func _exit_tree() -> void:
	if Net.peer_left.is_connected(_on_peer_left):
		Net.peer_left.disconnect(_on_peer_left)
	if get_tree():
		get_tree().paused = false
