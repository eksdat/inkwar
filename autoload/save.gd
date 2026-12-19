extends Node
## Perfil, equipamento, progresso e opções, salvos em user://inkwar_save.json.

const PATH := "user://inkwar_save.json"

const DEFAULTS := {
	"profile": {"name": "Jogador", "body": "f", "skin": 2, "hair": "longo", "hairc": 1, "outfit": "moletom", "outc": 2, "acc": "nada"},
	"load": {"w": 0, "mod": 0, "fin": 0, "tank": 1},
	"xp": 0,
	"settings": {
		"map": 0, "dur": 180, "diff": 1,
		"sens": 1.0, "invert_y": false, "fov": 72.0, "volume": 0.8,
		"fullscreen": false, "quality": 2, "names": true, "fx": true, "tex": false, "discord": true,
		"last_ip": "", "port": 24680,
	},
	"rec": {"m": 0, "w": 0, "mvp": 0, "mer": 0},
}

var data: Dictionary = {}
## Falso nos modos de teste (--autotest, --bot, --server): nada é gravado no perfil do jogador.
var persist := true


func _ready() -> void:
	load_data()
	apply_settings()


func load_data() -> void:
	data = DEFAULTS.duplicate(true)
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var json := JSON.new()
			var text := f.get_as_text()
			f.close()
			var parsed = null
			if json.parse(text) == OK:
				parsed = json.data
			else:
				# Arquivo danificado: guarda uma cópia para recuperação e segue com os padrões.
				push_warning("Progresso salvo danificado (linha %d); usando os padrões. Cópia em %s" % [json.get_error_line(), PATH + ".danificado"])
				DirAccess.copy_absolute(PATH, PATH + ".danificado")
			if parsed is Dictionary:
				for k in data.keys():
					if parsed.has(k):
						if data[k] is Dictionary and parsed[k] is Dictionary:
							for kk in parsed[k].keys():
								if data[k].has(kk):
									data[k][kk] = parsed[k][kk]
						elif not (data[k] is Dictionary):
							data[k] = parsed[k]
	_sanitize()


func _sanitize() -> void:
	var p: Dictionary = data.profile
	var l: Dictionary = data.load
	var s: Dictionary = data.settings
	p.name = str(p.name)
	if not valid_name(p.name):
		p.name = "Jogador"
	if not _has_id(GameData.BODIES, p.body): p.body = "f"
	if not _has_id(GameData.HAIRS, p.hair): p.hair = {"curto": "repartido", "rabo": "longo", "trancas": "longo", "cacheado": "coques", "coque": "coques", "moicano": "raspado"}.get(p.hair, "longo")
	if not _has_id(GameData.OUTFITS, p.outfit): p.outfit = "moletom" if p.outfit == "jaqueta" else "camiseta"
	if not _has_id(GameData.ACCS, p.acc): p.acc = "bone" if p.acc == "viseira" else "nada"
	p.skin = clampi(int(p.skin), 0, GameData.SKINS.size() - 1)
	p.hairc = clampi(int(p.hairc), 0, GameData.HAIRC.size() - 1)
	p.outc = clampi(int(p.outc), 0, GameData.OUTC.size() - 1)
	data.xp = maxi(0, int(data.xp))
	l.w = clampi(int(l.w), 0, GameData.WEAPONS.size() - 1)
	l.mod = clampi(int(l.mod), 0, 2)
	l.fin = clampi(int(l.fin), 0, GameData.FINISHES.size() - 1)
	l.tank = clampi(int(l.tank), 1, GameData.unlocked_tanks(data.xp))
	s.map = clampi(int(s.map), -1, 2)
	s.dur = int(s.dur) if int(s.dur) in GameData.DURS else 180
	s.diff = clampi(int(s.diff), 0, 2)
	s.sens = clampf(float(s.sens), 0.2, 3.0)
	s.fov = clampf(float(s.fov), 60.0, 95.0)
	s.volume = clampf(float(s.volume), 0.0, 1.0)
	s.quality = clampi(int(s.quality), 0, 2)
	s.port = clampi(int(s.port), 1024, 65535)
	for k in data.rec.keys():
		data.rec[k] = maxi(0, int(data.rec[k]))


func _has_id(list: Array, id) -> bool:
	for it in list:
		if it.id == id:
			return true
	return false


func valid_name(n: String) -> bool:
	var t := n.strip_edges()
	if t.length() < 2 or t.length() > 12:
		return false
	var re := RegEx.new()
	re.compile("^[\\p{L}\\p{N} ._-]+$")
	return re.search(t) != null


## Grava de forma atômica: escreve num arquivo temporário e troca pelo definitivo.
## Assim, duas instâncias do jogo ou uma queda no meio da gravação não deixam o arquivo pela metade.
func save_data() -> void:
	if not persist:
		return
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Não foi possível gravar o progresso (%s)." % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var err := DirAccess.rename_absolute(tmp, PATH)
	if err != OK:
		DirAccess.remove_absolute(PATH)
		err = DirAccess.rename_absolute(tmp, PATH)
	if err != OK:
		push_warning("Não foi possível gravar o progresso (%s)." % error_string(err))


## Modo de teste: começa dos padrões e não grava nada.
func use_ephemeral() -> void:
	persist = false
	data = DEFAULTS.duplicate(true)
	_sanitize()
	apply_settings()


func apply_settings() -> void:
	var s: Dictionary = data.settings
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, s.volume)))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if s.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


func reset_settings() -> void:
	var keep_ip: String = data.settings.last_ip
	data.settings = DEFAULTS.settings.duplicate(true)
	data.settings.last_ip = keep_ip
	apply_settings()
	save_data()


func wipe() -> void:
	data = DEFAULTS.duplicate(true)
	apply_settings()
	save_data()
