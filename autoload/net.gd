extends Node
## Sala e conexão. O servidor (anfitrião ou servidor dedicado) é a autoridade:
## ele monta os times, completa as vagas com bots e começa a partida.
## No modo solo usamos OfflineMultiplayerPeer, então o mesmo código roda sem rede.

signal lobby_updated
signal session_started
signal session_ended(reason: String)
signal match_started(roster: Array, cfg: Dictionary)
signal peer_left(id: int)

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 12
const TEAM_SIZE := 4

var players := {}          # id -> {name, app, load, team}
var cfg := {"map": 0, "dur": 180, "diff": 1}
var leader := 1
var online := false
var dedicated := false
var in_match := false
## Só para testar a guarda do servidor (--cheat-test): o cliente tenta correr 3x e mandar tiro com dano falso.
var cheat_test := "--cheat-test" in OS.get_cmdline_user_args()
var status := ""


## Versão do jogo usada no aperto de mão: quem tiver versão diferente da sala é recusado com aviso,
## antes de qualquer RPC (versões diferentes podem ter RPCs diferentes e dessincronizar a partida).
var game_version := str(ProjectSettings.get_setting("application/config/version", "0"))


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fake-version="):  # só para testar a recusa por versão
			game_version = a.substr(15)
	var sm := multiplayer as SceneMultiplayer
	sm.auth_callback = _on_auth
	sm.auth_timeout = 6.0
	sm.peer_authenticating.connect(_on_peer_authenticating)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)


func my_id() -> int:
	return multiplayer.get_unique_id()


func is_leader() -> bool:
	return my_id() == leader


func my_info() -> Dictionary:
	return {"name": Save.data.profile.name, "app": Save.data.profile.duplicate(), "load": Save.data.load.duplicate(), "team": -1}


func _reset() -> void:
	players.clear()
	in_match = false
	leader = 1
	status = ""


func start_solo() -> void:
	_close_peer()
	_reset()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	var me := my_info()
	me.team = randi() % 3
	players[1] = me
	leader = 1
	cfg = {"map": Save.data.settings.map, "dur": Save.data.settings.dur, "diff": Save.data.settings.diff}


func host(port: int) -> int:
	_close_peer()
	_reset()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		status = "Não deu para abrir a sala na porta %d. Ela pode estar em uso; tente outra." % port
		return err
	multiplayer.multiplayer_peer = peer
	# os clientes não falam direto entre si: tudo passa pelo servidor, que confere antes de repassar
	(multiplayer as SceneMultiplayer).server_relay = false
	online = true
	cfg = {"map": Save.data.settings.map, "dur": Save.data.settings.dur, "diff": Save.data.settings.diff}
	if dedicated:
		leader = 0
	else:
		var me := my_info()
		me.team = 0
		players[1] = me
		leader = 1
	status = "Sala aberta na porta %d." % port
	session_started.emit()
	_broadcast()
	return OK


func join(ip: String, port: int) -> int:
	_close_peer()
	_reset()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		status = "Endereço inválido. Confira o IP e a porta."
		return err
	multiplayer.multiplayer_peer = peer
	online = true
	status = "Conectando a %s:%d…" % [ip, port]
	return OK


func leave(reason := "") -> void:
	_close_peer()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	_reset()
	if reason != "":
		print("[InkWar] %s" % reason)
		session_ended.emit(reason)


func _close_peer() -> void:
	var p := multiplayer.multiplayer_peer
	if p and not (p is OfflineMultiplayerPeer):
		p.close()


# ---------- aperto de mão (versão) ----------

func _on_peer_authenticating(id: int) -> void:
	# o cliente se apresenta; o servidor espera
	if not multiplayer.is_server() and id == 1:
		(multiplayer as SceneMultiplayer).send_auth(1, ("INKWAR|" + game_version).to_utf8_buffer())


func _on_auth(id: int, data: PackedByteArray) -> void:
	var sm := multiplayer as SceneMultiplayer
	var msg := data.get_string_from_utf8()
	if multiplayer.is_server():
		if msg == "INKWAR|" + game_version:
			sm.send_auth(id, ("OK|" + game_version).to_utf8_buffer())
			sm.complete_auth(id)
		else:
			var theirs := msg.trim_prefix("INKWAR|") if msg.begins_with("INKWAR|") else "?"
			sm.send_auth(id, ("VER|" + game_version).to_utf8_buffer())
			print("[InkWar] Recusado: jogador com a versão %s (a sala é %s)." % [theirs, game_version])
			# o cliente sai sozinho ao ler o aviso; se não sair, o tempo do aperto de mão (auth_timeout) derruba
	elif id == 1:
		if msg.begins_with("OK|"):
			sm.complete_auth(1)
		elif msg.begins_with("VER|"):
			leave("A sala está na versão %s e o seu jogo na %s. Baixe a versão mais nova do repositório e tente de novo." % [msg.trim_prefix("VER|"), game_version])


# ---------- eventos de conexão ----------

func _on_connected() -> void:
	status = "Conectado. Entrando na sala…"
	_register.rpc_id(1, my_info())


func _on_failed() -> void:
	leave("Não foi possível conectar. Confira o IP, a porta e se o anfitrião abriu a sala.")


func _on_server_gone() -> void:
	leave("O anfitrião fechou a sala.")


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	# Adiado: durante este sinal o ENet ainda lista o par que saiu, e um envio
	# para "todos" tentaria mandar pacote para ele.
	_drop_peer.call_deferred(id)


func _drop_peer(id: int) -> void:
	if players.has(id):
		players.erase(id)
		if leader == id:
			leader = 1 if not dedicated else (players.keys()[0] if players.size() > 0 else 0)
		peer_left.emit(id)
		_broadcast()


@rpc("any_peer", "reliable")
func _register(info: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if in_match:
		_rejected.rpc_id(id, "A partida já começou. Tente de novo quando ela acabar.")
		_kick_later(id)
		return
	if players.size() >= MAX_PLAYERS:
		_rejected.rpc_id(id, "A sala está cheia (12 jogadores).")
		_kick_later(id)
		return
	var clean := _clean_info(info)
	clean.team = _team_with_room(-1)
	players[id] = clean
	if leader == 0 or not players.has(leader):
		leader = id
	_broadcast()


func _kick_later(id: int) -> void:
	await get_tree().create_timer(0.4).timeout
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(id)


@rpc("authority", "reliable")
func _rejected(msg: String) -> void:
	leave(msg)


func _clean_info(info: Dictionary) -> Dictionary:
	var name_s := str(info.get("name", "Jogador")).strip_edges().left(12)
	if not Save.valid_name(name_s):
		name_s = "Jogador"
	var app: Dictionary = info.get("app", {})
	var ld: Dictionary = info.get("load", {})
	var clean_app := Save.DEFAULTS.profile.duplicate()
	for k in clean_app.keys():
		if app.has(k):
			clean_app[k] = app[k]
	clean_app.skin = clampi(int(clean_app.skin), 0, GameData.SKINS.size() - 1)
	clean_app.hairc = clampi(int(clean_app.hairc), 0, GameData.HAIRC.size() - 1)
	clean_app.outc = clampi(int(clean_app.outc), 0, GameData.OUTC.size() - 1)
	return {
		"name": name_s,
		"app": clean_app,
		"load": {"w": clampi(int(ld.get("w", 0)), 0, 9), "mod": clampi(int(ld.get("mod", 0)), 0, 2), "fin": clampi(int(ld.get("fin", 0)), 0, 5), "tank": clampi(int(ld.get("tank", 1)), 1, 5)},
		"team": -1,
	}


func _team_count(t: int, except_id := -1) -> int:
	var n := 0
	for id in players:
		if id != except_id and players[id].team == t:
			n += 1
	return n


func _team_with_room(except_id: int) -> int:
	var best := 0
	for t in 3:
		if _team_count(t, except_id) < _team_count(best, except_id):
			best = t
	return best


func _broadcast() -> void:
	if multiplayer.is_server():
		_sync.rpc(players, cfg, leader)


@rpc("authority", "call_local", "reliable")
func _sync(p: Dictionary, c: Dictionary, l: int) -> void:
	players = p
	cfg = c
	leader = l
	lobby_updated.emit()


# ---------- pedidos da sala ----------

func request_team(t: int) -> void:
	if multiplayer.is_server():
		_set_team(my_id(), t)
	else:
		_req_team.rpc_id(1, t)


@rpc("any_peer", "reliable")
func _req_team(t: int) -> void:
	_set_team(multiplayer.get_remote_sender_id(), t)


func _set_team(id: int, t: int) -> void:
	if in_match or not players.has(id) or t < 0 or t > 2:
		return
	if _team_count(t, id) >= TEAM_SIZE:
		return
	players[id].team = t
	_broadcast()


func update_my_info() -> void:
	if not online or in_match:
		if players.has(1) and not online:
			var keep_team: int = players[1].team
			players[1] = my_info()
			players[1].team = keep_team
		return
	if multiplayer.is_server():
		_apply_info(my_id(), my_info())
	else:
		_req_info.rpc_id(1, my_info())


@rpc("any_peer", "reliable")
func _req_info(info: Dictionary) -> void:
	_apply_info(multiplayer.get_remote_sender_id(), info)


func _apply_info(id: int, info: Dictionary) -> void:
	if not players.has(id):
		return
	var keep_team: int = players[id].team
	players[id] = _clean_info(info)
	players[id].team = keep_team
	_broadcast()


func request_cfg(c: Dictionary) -> void:
	if multiplayer.is_server() and (is_leader() or dedicated):
		_apply_cfg(my_id(), c)
	else:
		_req_cfg.rpc_id(1, c)


@rpc("any_peer", "reliable")
func _req_cfg(c: Dictionary) -> void:
	_apply_cfg(multiplayer.get_remote_sender_id(), c)


func _apply_cfg(id: int, c: Dictionary) -> void:
	if id != leader or in_match:
		return
	cfg = {"map": clampi(int(c.get("map", 0)), -1, 2), "dur": clampi(int(c.get("dur", 180)), 20, 600), "diff": clampi(int(c.get("diff", 1)), 0, 2)}
	_broadcast()


func request_start() -> void:
	if multiplayer.is_server():
		if is_leader():
			_start_match()
	else:
		_req_start.rpc_id(1)


@rpc("any_peer", "reliable")
func _req_start() -> void:
	if multiplayer.get_remote_sender_id() == leader:
		_start_match()


# ---------- início da partida ----------

func _start_match() -> void:
	if in_match:
		return
	in_match = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var map_i: int = cfg.map if cfg.map >= 0 else rng.randi_range(0, 2)
	var names: Array = GameData.BOT_NAMES.duplicate()
	for id in players:
		names.erase(players[id].name)
	names.shuffle()
	var roles := ["longo", "pintor", "curto", "apoio"]
	var max_tank := 1
	for id in players:
		max_tank = maxi(max_tank, int(players[id].load.tank))
	var tank_set := []
	for i in TEAM_SIZE:
		tank_set.append(rng.randi_range(1, max_tank))
	var roster := []
	var bot_id := 1000
	for t in 3:
		var humans := []
		for id in players:
			if players[id].team == t:
				humans.append(id)
		var free_roles := roles.duplicate()
		for id in humans:
			var info: Dictionary = players[id]
			free_roles.erase(GameData.WEAPONS[info.load.w].role)
			roster.append({"id": id, "name": info.name, "team": t, "bot": false, "app": info.app,
				"w": info.load.w, "mod": info.load.mod, "fin": info.load.fin, "tank": info.load.tank})
		var tanks := tank_set.duplicate()
		tanks.shuffle()
		for i in TEAM_SIZE - humans.size():
			var role: String = free_roles[i % free_roles.size()] if free_roles.size() > 0 else roles[rng.randi() % 4]
			var opts := []
			for wi in GameData.WEAPONS.size():
				if GameData.WEAPONS[wi].role == role:
					opts.append(wi)
			roster.append({"id": bot_id, "name": names.pop_back() if names.size() > 0 else "Bot %d" % bot_id, "team": t, "bot": true,
				"app": GameData.random_app(rng), "w": opts[rng.randi() % opts.size()], "mod": rng.randi() % 3,
				"fin": rng.randi() % GameData.FINISHES.size(), "tank": tanks[i % tanks.size()]})
			bot_id += 1
	var c := {"map": map_i, "dur": cfg.dur, "diff": cfg.diff, "seed": rng.randi()}
	_begin.rpc(roster, c)


@rpc("authority", "call_local", "reliable")
func _begin(roster: Array, c: Dictionary) -> void:
	in_match = true
	match_started.emit(roster, c)


## Chamado pelo servidor quando a partida termina.
func match_finished() -> void:
	in_match = false
	if multiplayer.is_server():
		_set_in_match.rpc(false)


@rpc("authority", "call_local", "reliable")
func _set_in_match(v: bool) -> void:
	in_match = v
