class_name NetGuard
extends RefCounted
## Guarda do servidor: confere o que os clientes mandam antes de aceitar.
##
## - Movimento: posição nova longe demais da última aceita (velocidade impossível, teletransporte,
##   fora do mapa) é recusada e o servidor devolve o jogador para a última posição boa.
## - Tiros: o servidor não confia em dano, raio de tinta, time nem alcance que o cliente manda;
##   refaz tudo a partir da arma do jogador, limita a cadência e confere de onde o tiro saiu.
## - Atraso: tiros de clientes andam para a frente metade do ping (até 120 ms) ao chegar,
##   para o acerto bater com o que o atirador viu.
## Também conta o que recusou, para a telemetria.

const MOVE_SLACK := 0.9          # metros de folga por pacote (oscilação da rede)
const MAX_LEAD := 0.12           # segundos de compensação de atraso, no máximo

var game = null
var corrections := 0
var shots_rejected := 0
var shots_accepted := 0
var _last := {}                  # pid -> {pos, ms}
var _bucket := {}                # pid -> {tokens, ms, bomb_ms}
var _rtt_sum := 0.0
var _rtt_n := 0


func _init(g) -> void:
	game = g


## Zera a referência do jogador (nascimento e renascimento são decididos pelo servidor).
func reset(pid: int, pos: Vector3) -> void:
	_last[pid] = {"pos": pos, "ms": Time.get_ticks_msec()}


## Confere a posição que o dono do jogador mandou. Devolve true se aceitou.
## Usa um "orçamento de distância": cada pacote ganha o quanto daria para andar no tempo que passou,
## com um teto pequeno para picos de rede. Correr mais rápido que o jogo permite esgota o orçamento.
func check_move(p: Player, pos: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	var l: Dictionary = _last.get(p.pid, {})
	if l.is_empty():
		# primeira mensagem: compara com a posição onde o servidor fez o jogador nascer
		l = {"pos": p.global_position, "ms": now - 50, "budget": 1.5}
	var dt := clampf((now - int(l.ms)) / 1000.0, 0.0, 1.0)
	var last_pos: Vector3 = l.pos
	var dxz := Vector2(pos.x - last_pos.x, pos.z - last_pos.z).length()
	# a forma de nado na própria tinta é o mais rápido do jogo (1,9x); 10% de folga
	var rate := p.speed * 2.1
	var budget := minf(float(l.get("budget", 1.5)) + rate * dt, rate * 0.5 + MOVE_SLACK)
	var up := pos.y - last_pos.y
	var ok := dxz <= budget and up <= 9.0 * maxf(dt, 0.05) + 0.6 and pos.y > -6.0
	if ok and game.geo and not game.geo.inside(pos.x, pos.z, -0.5):
		ok = false
	if ok:
		_last[p.pid] = {"pos": pos, "ms": now, "budget": budget - dxz}
	else:
		corrections += 1
		_last[p.pid] = {"pos": last_pos, "ms": now, "budget": budget}
	return ok


func last_good(pid: int) -> Vector3:
	return _last.get(pid, {}).get("pos", Vector3.ZERO)


## Refaz os tiros que o cliente mandou com os números da arma dele. Vazio = recusado.
func sanitize_fire(p: Player, specs: PackedFloat32Array, sender: int) -> PackedFloat32Array:
	var n := ProjectileSystem.N
	var count := specs.size() / n
	if count < 1 or count > 12 or not p.alive or game.phase != "play":
		shots_rejected += maxi(1, count)
		return PackedFloat32Array()
	var w: Dictionary = p.w
	var kind0 := int(specs[0])
	# cadência: balde de fichas por jogador (bomba tem regra própria)
	var now := Time.get_ticks_msec()
	var pellets: float = maxf(1.0, float(w.get("pellets", 1)))
	var rate: float = float(w.rate) * pellets * 1.3
	var cap := pellets * 3.0 + 2.0
	var b: Dictionary = _bucket.get(p.pid, {"tokens": cap, "ms": now, "bomb_ms": -100000})
	b.tokens = minf(cap, float(b.tokens) + rate * (now - int(b.ms)) / 1000.0)
	b.ms = now
	if kind0 == 2:
		if now - int(b.bomb_ms) < 900:
			shots_rejected += 1
			_bucket[p.pid] = b
			return PackedFloat32Array()
		b.bomb_ms = now
	elif float(b.tokens) < count:
		shots_rejected += count
		_bucket[p.pid] = b
		return PackedFloat32Array()
	else:
		b.tokens = float(b.tokens) - count
	_bucket[p.pid] = b
	var out := PackedFloat32Array()
	var base := p.global_position
	for i in count:
		var s := specs.slice(i * n, (i + 1) * n)
		var k := int(s[0])
		var m := Vector3(s[3], s[4], s[5])
		if m.distance_to(base + Vector3(0, 1.0, 0)) > 2.5 or k < 0 or k > 2:
			shots_rejected += 1
			continue
		s[1] = game.slot_of(p.pid)
		s[2] = p.team
		match k:
			0:
				var v := Vector3(s[6], s[7], s[8])
				var spd := float(w.speed) * 1.08
				if v.length() > spd:
					v = v.normalized() * spd
				s[6] = v.x
				s[7] = v.y
				s[8] = v.z
				s[9] = clampf(s[9], 0.05, float(w.range) * 1.18 / maxf(1.0, float(w.speed)))
				s[10] = clampf(s[10], 35.0, 100.0) if w.kind == "charge" else float(w.dmg)
				s[11] = float(w.splat)
				s[12] = float(w.trail)
				s[13] = clampf(s[13], GameData.TRAIL_R, GameData.TRAIL_R_CHARGE)
			1:
				var t := Vector3(s[6], s[7], s[8])
				var flat := Vector2(t.x - base.x, t.z - base.z)
				if flat.length() > float(w.range) * 1.15:
					var d := flat.normalized() * float(w.range)
					t = Vector3(base.x + d.x, game.paint.surface_height(base.x + d.x, base.z + d.y), base.z + d.y)
				s[6] = t.x
				s[7] = t.y
				s[8] = t.z
				s[9] = maxf(0.3, s[9])
				s[10] = float(w.dmg)
				s[11] = float(w.splat)
				s[12] = 0.0
				s[13] = 0.0
			2:
				var v2 := Vector3(s[6], s[7], s[8])
				var lim := float(GameData.BOMB.speed) + float(GameData.BOMB.up) + 1.0
				if v2.length() > lim:
					v2 = v2.normalized() * lim
				s[6] = v2.x
				s[7] = v2.y
				s[8] = v2.z
				s[9] = float(GameData.BOMB.fuse)
				s[10] = float(GameData.BOMB.dmg)
				s[11] = float(GameData.BOMB.radius)
				s[12] = 0.0
				s[13] = 0.0
		out.append_array(s)
		shots_accepted += 1
	return out


## Metade do ping do cliente, em segundos, até MAX_LEAD (0 para o próprio servidor).
func lead_for(peer: int) -> float:
	if peer <= 1:
		return 0.0
	var mp = game.multiplayer.multiplayer_peer
	if not (mp is ENetMultiplayerPeer):
		return 0.0
	var pp: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(peer)
	if pp == null:
		return 0.0
	var rtt := pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	_rtt_sum += rtt
	_rtt_n += 1
	return clampf(rtt / 2000.0, 0.0, MAX_LEAD)


func avg_rtt_ms() -> float:
	return _rtt_sum / _rtt_n if _rtt_n > 0 else 0.0
