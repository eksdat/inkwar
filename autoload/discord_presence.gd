extends Node
## Discord Rich Presence do InkWar: mostra no perfil do Discord o que o jogador está fazendo.
##
## Módulo opcional e isolado. O jogo não depende dele: sem o Discord aberto, sem o addon,
## sem Application ID, em servidor sem tela ou com a opção desligada, ele simplesmente não faz nada.
##
## Biblioteca: "Discord Rich Presence (pure GDScript)" v1.1 de SlayHorizon (MIT), copiada em
## res://addons/discord_rich_presence/ (commit a4c30b4). Ela fala com o Discord pelo canal local
## (pipe no Windows, socket via netcat no macOS e no Linux), tenta de novo a cada 20 s quando o
## Discord está fechado e nunca trava o jogo. API usada: app_id, set_activity(), clear_activity()
## e os sinais presence_connected e presence_disconnected.
##
## Este módulo só observa o jogo (a cena principal e os autoloads Net e Save) uma vez por segundo
## e manda uma presença nova quando o estado muda. Nada de IP, porta, nome de outros jogadores ou
## identificadores: só o estado, o mapa, o time, contagens e horários.
##
## Estados: menu, options (configurações), lobby (sala), match (partida), results (resultado).

signal activity_changed(state: String, activity: Dictionary)

## Application ID do InkWar no Discord Developer Portal. Pode ser trocado em
## Configurações do Projeto > inkwar/discord/application_id, sem mexer neste arquivo.
const APP_ID_DEFAULT := "1583675452265078846"
const ADDON_PATH := "res://addons/discord_rich_presence/discord_rich_presence.gd"
## Chaves das imagens enviadas em Rich Presence > Art Assets no Developer Portal.
const IMG_BANNER := "inkwar_banner"
const IMG_ICON := "inkwar_icon"
const IMG_RANKED := "ranked"
const IMG_MENU := "main_menu"
## Intervalo entre leituras do estado do jogo e intervalo mínimo entre envios ao Discord
## (o Discord limita a frequência de atualizações de presença).
const POLL_SECONDS := 1.0
const MIN_SEND_SECONDS := 2.5

var state := "off"
var last_activity: Dictionary = {}
var connected := false

var _client: Node = null
var _poll_left := 0.0
var _sent_json := ""
var _pending_json := ""
var _pending: Dictionary = {}
var _last_send_ms := -100000
var _match_start := 0
var _match_seen: Object = null
var _party_id := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _allowed():
		_start()


func app_id() -> String:
	return str(ProjectSettings.get_setting("inkwar/discord/application_id", APP_ID_DEFAULT)).strip_edges()


## Pode rodar aqui? Sem tela (servidor e testes headless) ou com a opção desligada, não.
func _allowed() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not bool(Save.data.settings.get("discord", true)):
		return false
	if app_id().is_empty() or not app_id().is_valid_int():
		push_warning("Discord: Application ID ausente ou inválido; presença desligada.")
		return false
	return ResourceLoader.exists(ADDON_PATH)


func _start() -> void:
	if _client:
		return
	var scr = load(ADDON_PATH)
	if not (scr is GDScript) or not (scr as GDScript).can_instantiate():
		push_warning("Discord: não foi possível carregar o addon; presença desligada.")
		return
	var c = (scr as GDScript).new()
	if not (c is Node) or not c.has_method("set_activity") or not c.has_method("clear_activity"):
		push_warning("Discord: o addon não tem a API esperada; presença desligada.")
		if c is Node:
			(c as Node).free()
		return
	_client = c
	_client.name = "DiscordClient"
	_client.set("app_id", app_id())
	if _client.has_signal("presence_connected"):
		_client.connect("presence_connected", _on_connected)
	if _client.has_signal("presence_disconnected"):
		_client.connect("presence_disconnected", _on_disconnected)
	add_child(_client)
	_sent_json = ""
	_poll_left = 0.0


func _stop() -> void:
	if _client == null:
		return
	clear_now()
	_client.queue_free()
	_client = null
	connected = false
	state = "off"


func _on_connected(_user: Dictionary) -> void:
	# o objeto de usuário do Discord não é guardado nem usado
	connected = true  # o próprio addon reenvia a última presença pedida


func _on_disconnected() -> void:
	connected = false


func _process(delta: float) -> void:
	# a opção pode ser ligada e desligada na tela de Opções
	var want := bool(Save.data.settings.get("discord", true))
	if want and _client == null and _allowed():
		_start()
	elif not want and _client != null:
		_stop()
	if _client == null:
		return
	_poll_left -= delta
	if _poll_left <= 0.0:
		_poll_left = POLL_SECONDS
		_poll()
	_flush()


func _poll() -> void:
	var built := _build()
	var st: String = built[0]
	var act: Dictionary = built[1]
	var js := JSON.stringify(act)
	if js == _pending_json or (js == _sent_json and _pending_json == ""):
		return
	state = st
	_pending = act
	_pending_json = js


func _flush() -> void:
	if _pending_json == "" or _client == null:
		return
	var now := Time.get_ticks_msec()
	if now - _last_send_ms < int(MIN_SEND_SECONDS * 1000.0):
		return
	_last_send_ms = now
	_client.call("set_activity", _pending)
	last_activity = _pending
	_sent_json = _pending_json
	_pending_json = ""
	activity_changed.emit(state, last_activity)


## Apaga a presença na hora (ao fechar o jogo). Usa o próprio ciclo do addon para enviar.
func clear_now() -> void:
	if _client == null:
		return
	_client.call("clear_activity")
	if _client.has_method("_process"):
		_client.call("_process", 0.0)
	last_activity = {}
	_sent_json = ""
	_pending_json = ""
	activity_changed.emit("off", {})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		clear_now()


# ---------------- leitura do estado do jogo ----------------

## Devolve [estado, activity] a partir da cena principal. Nunca falha: o que não existir vira menu.
func _build() -> Array:
	var main := get_tree().current_scene
	var results = main.get("results") if main else null
	var match_node = main.get("match_node") if main else null
	var menu = main.get("menu") if main else null
	if results is Node and is_instance_valid(results):
		return ["results", _results(results)]
	if match_node is Node and is_instance_valid(match_node) and match_node.get("me") != null:
		return ["match", _match(match_node)]
	_match_seen = null
	var screen := str(menu.get("screen")) if menu is Node and is_instance_valid(menu) else "home"
	if screen == "lobby" and Net.online:
		return ["lobby", _lobby()]
	if not Net.online:
		_party_id = ""
	if screen == "options":
		return ["options", _activity("Nas configurações", "", IMG_MENU, "InkWar", IMG_ICON, _level_text())]
	var det: String = {
		"home": "No menu principal",
		"solo": "Preparando uma partida contra bots",
		"online": "Procurando uma sala",
		"char": "Montando o visual",
		"arsenal": "Escolhendo a arma",
		"help": "Vendo como jogar",
	}.get(screen, "No menu principal")
	return ["menu", _activity(det, "", IMG_MENU, "InkWar", IMG_ICON, _level_text())]


func _lobby() -> Dictionary:
	if _party_id == "":
		_party_id = _random_id()
	var n := Net.players.size()
	var det := "Na sala, esperando a partida"
	var m: int = int(Net.cfg.get("map", -1))
	if m >= 0 and m < GameData.MAPS.size():
		det = "Na sala: %s" % GameData.MAPS[m].name
	var a := _activity(det, "%d de %d jogadores" % [n, Net.MAX_PLAYERS], IMG_BANNER, "Sala online", IMG_ICON, "InkWar")
	a["party"] = {"id": _party_id, "size": [n, Net.MAX_PLAYERS]}
	return a


func _match(m: Node) -> Dictionary:
	var me = m.get("me")
	var team: int = int(me.get("team")) if me else 0
	var cfg = m.get("cfg")
	var map_i: int = int((cfg as Dictionary).get("map", 0)) if cfg is Dictionary else 0
	var map_name := _map_name(map_i)
	var phase := str(m.get("phase"))
	var online := bool(m.get("online"))
	if _match_seen != m:
		_match_seen = m
		_match_start = 0
	var det := "Começando: %s" % map_name
	if phase == "play":
		det = "Partida: %s" % map_name
	elif phase == "end":
		det = "Fim de partida: %s" % map_name
	var tn: Dictionary = GameData.TEAMS[clampi(team, 0, 2)]
	var st := "Equipe %s %s" % [tn.name, tn.sym]
	var humans := 0
	var total := 0
	var ps = m.get("players")
	if ps is Dictionary:
		for pid in ps:
			total += 1
			var p = ps[pid]
			if p is Node and not bool(p.get("is_bot")):
				humans += 1
	var a := _activity(det, st, IMG_BANNER, map_name, IMG_RANKED if online else IMG_ICON, "Partida online" if online else "Contra bots")
	if online:
		if _party_id == "":
			_party_id = _random_id()
		a["party"] = {"id": _party_id, "size": [maxi(1, humans), Net.MAX_PLAYERS]}
	elif total > 0:
		a["state"] = "%s, com %d bots" % [st, total - 1]
	if phase == "play":
		if _match_start == 0:
			var played: float = float(m.get("dur")) - float(m.get("left"))
			_match_start = int(Time.get_unix_time_from_system() - maxf(0.0, played))
		a["timestamps"] = {"start": _match_start}
	return a


func _results(r: Node) -> Dictionary:
	_match_seen = null
	var res = r.get("res")
	var map_name := "InkWar"
	var st := "Partida encerrada"
	if res is Dictionary and res.has("counts"):
		map_name = _map_name(int(res.get("map", 0)))
		var counts: Array = res.counts
		var best := 0
		for k in 3:
			if counts[k] > counts[best]:
				best = k
		var tie := false
		for k in 3:
			if k != best and counts[k] == counts[best]:
				tie = true
		var tn: Dictionary = GameData.TEAMS[best]
		st = "Empate" if tie else "Vitória %s %s %s" % [tn.get("de", "da"), tn.name, tn.sym]
		# colocação do time do jogador (sem nome nem identificador de ninguém)
		var mine := -1
		for row in res.get("rows", []):
			if row is Dictionary and int(row.get("pid", 0)) == multiplayer.get_unique_id():
				mine = int(row.get("team", -1))
		if mine >= 0 and not tie:
			var place := 1
			for k in 3:
				if k != mine and counts[k] > counts[mine]:
					place += 1
			st += ", seu time em %dº" % place
	var online := Net.online
	return _activity("Resultado: %s" % map_name, st, IMG_BANNER, map_name, IMG_RANKED if online else IMG_ICON, "Partida online" if online else "Contra bots")


# ---------------- montagem ----------------

func _activity(details: String, st: String, large: String, large_text: String, small: String, small_text: String) -> Dictionary:
	var assets := {"large_image": large, "large_text": large_text.left(120)}
	if small != "":
		assets["small_image"] = small
		assets["small_text"] = small_text.left(120)
	var a := {"details": details.left(120), "assets": assets}
	# um "state" presente mas vazio faz o Discord recusar a presença inteira
	if st != "":
		a["state"] = st.left(120)
	return a


func _map_name(i: int) -> String:
	if i >= 0 and i < GameData.MAPS.size():
		return str(GameData.MAPS[i].name)
	return "InkWar"


func _level_text() -> String:
	return "Nível %d" % int(GameData.level_info(Save.data.xp).l)


## Identificador aleatório da sala para o Discord agrupar os jogadores. Não vem de IP nem de nome.
func _random_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "inkwar-%08x%08x" % [rng.randi(), rng.randi()]
