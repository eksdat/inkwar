extends Node
## Dados fixos do jogo: times, armas, arenas, visuais e controles.
## Unidades em metros e segundos.

const TEAMS := [
	{"name": "Maré", "de": "da", "color": Color("3478f6"), "dark": Color("1f4fb3"), "sym": "▲"},
	{"name": "Brasa", "de": "da", "color": Color("d92d3a"), "dark": Color("98161f"), "sym": "■"},
	{"name": "Mangue", "de": "do", "color": Color("97de3d"), "dark": Color("5f9a1d"), "sym": "●"},
]

const ROLES := {
	"longo": "Longo alcance",
	"pintor": "Pintor",
	"curto": "Curto alcance",
	"apoio": "Apoio",
}

const BASE_SPEED := 5.1
const PLAYER_R := 0.35
## Altura da cápsula de colisão; referência única para arte, Blender e jogo (nada no modelo passa disso).
const PLAYER_H := 1.3
const GRAVITY := 22.0
const JUMP_SPEED := 7.6
const RESPAWN_TIME := 4.0
const SPAWN_SHIELD := 1.5

## kind: shot (tiro reto), roll (rolo), charge (carrega e solta), lob (balão por cima), burst (rajada)
## st: notas de 1 a 6 mostradas no Arsenal. Toda arma soma 16 pontos.
const WEAPONS := [
	{"id": "spray", "name": "Spray", "role": "apoio", "kind": "shot",
		"desc": "Faz de tudo um pouco.",
		"range": 8.25, "rate": 6.0, "dmg": 20.0, "cost": 1.2, "speed": 19.0, "spread": 0.08,
		"splat": 0.38, "trail": 0.65, "mob": 1.0, "pellets": 1,
		"st": {"alc": 3, "pow": 3, "cov": 3, "mob": 3, "eco": 4}},
	{"id": "mangueira", "name": "Mangueira", "role": "longo", "kind": "shot",
		"desc": "Jato longo e sem pausa. Bebe tinta e te deixa lento enquanto atira.",
		"range": 10.0, "rate": 12.0, "dmg": 9.0, "cost": 0.9, "speed": 21.0, "spread": 0.04,
		"splat": 0.28, "trail": 0.5, "mob": 1.04, "fire_slow": 0.78, "pellets": 1,
		"st": {"alc": 4, "pow": 3, "cov": 4, "mob": 3, "eco": 2}},
	{"id": "rolo", "name": "Rolo", "role": "pintor", "kind": "roll",
		"desc": "Segure e corra: pinta uma faixa larga e atropela quem estiver na frente. Parado, joga um leque de tinta.",
		"range": 3.75, "rate": 1.6, "dmg": 24.0, "cost": 6.0, "speed": 13.0, "spread": 0.55,
		"splat": 0.4, "trail": 0.0, "mob": 1.0, "pellets": 5, "roll_w": 0.7, "roll_cost": 2.0, "roll_dmg": 45.0,
		"st": {"alc": 1, "pow": 4, "cov": 5, "mob": 3, "eco": 3}},
	{"id": "pincel", "name": "Pincel Largo", "role": "pintor", "kind": "shot",
		"desc": "Pinceladas curtas e muito rápidas.",
		"range": 4.5, "rate": 5.0, "dmg": 14.0, "cost": 1.6, "speed": 15.5, "spread": 0.34,
		"splat": 0.33, "trail": 0.0, "mob": 1.15, "pellets": 3,
		"st": {"alc": 2, "pow": 3, "cov": 4, "mob": 5, "eco": 2}},
	{"id": "balde", "name": "Balde", "role": "pintor", "kind": "shot", "line": true,
		"desc": "Joga uma onda de tinta reta. Cobre muito chão.",
		"range": 6.75, "rate": 1.8, "dmg": 18.0, "cost": 5.0, "speed": 14.0, "spread": 0.14,
		"splat": 0.48, "trail": 0.0, "mob": 1.0, "pellets": 6,
		"st": {"alc": 3, "pow": 3, "cov": 5, "mob": 3, "eco": 2}},
	{"id": "aerografo", "name": "Aerógrafo", "role": "longo", "kind": "charge",
		"desc": "Segure para carregar, solte para acertar de longe. Carga cheia derruba com um tiro.",
		"range": 14.5, "rate": 1.0, "dmg": 100.0, "cost": 8.0, "speed": 40.0, "spread": 0.0,
		"splat": 0.35, "trail": 0.35, "mob": 0.96, "charge_t": 0.9, "pellets": 1,
		"st": {"alc": 5, "pow": 4, "cov": 2, "mob": 2, "eco": 3}},
	{"id": "leque", "name": "Pincel Leque", "role": "curto", "kind": "shot",
		"desc": "Leque de gotas. Forte de perto, fraco de longe.",
		"range": 5.25, "rate": 2.2, "dmg": 12.0, "cost": 3.5, "speed": 17.5, "spread": 0.5,
		"splat": 0.3, "trail": 0.0, "mob": 1.06, "pellets": 6,
		"st": {"alc": 2, "pow": 4, "cov": 3, "mob": 4, "eco": 3}},
	{"id": "baloes", "name": "Lança-Balões", "role": "apoio", "kind": "lob",
		"desc": "Balão de tinta por cima da cobertura. Estoura numa área grande.",
		"range": 10.75, "rate": 1.25, "dmg": 50.0, "cost": 7.0, "speed": 11.75, "spread": 0.0,
		"splat": 1.1, "trail": 0.0, "mob": 1.0, "pellets": 1,
		"st": {"alc": 4, "pow": 2, "cov": 4, "mob": 3, "eco": 3}},
	{"id": "gotejador", "name": "Gotejador", "role": "curto", "kind": "shot",
		"desc": "Gotas pequenas, rápidas e sem fim.",
		"range": 6.25, "rate": 11.0, "dmg": 11.0, "cost": 0.8, "speed": 17.5, "spread": 0.16,
		"splat": 0.25, "trail": 0.75, "mob": 1.1, "pellets": 1,
		"st": {"alc": 2, "pow": 3, "cov": 3, "mob": 4, "eco": 4}},
	{"id": "pistola", "name": "Pistola de Pintura", "role": "longo", "kind": "burst",
		"desc": "Rajadas de três tiros, longe e certeiras.",
		"range": 10.75, "rate": 1.5, "dmg": 28.0, "cost": 1.6, "speed": 22.5, "spread": 0.035,
		"splat": 0.35, "trail": 0.7, "mob": 1.0, "burst": 3, "burst_gap": 0.07, "pellets": 1,
		"st": {"alc": 4, "pow": 3, "cov": 2, "mob": 3, "eco": 4}},
]

## Bomba de tinta: arma secundária de todos (botão direito ou Q).
## Cobertura de tinta: multiplica o raio de toda tinta que cai (tiro, rastro, rolo, balão, bomba, respingo).
## Não mexe no raio de dano. Vale igual para todas as armas, então o equilíbrio entre elas não muda.
const PAINT_MUL := 1.6
## Distância entre as gotas do rastro dos tiros, em relação ao valor "trail" de cada arma.
## Menor = rastro contínuo (antes saía pontilhado).
const TRAIL_GAP := 0.55
## Raio-base das gotas do rastro (antes de PAINT_MUL): tiro normal e tiro carregado.
const TRAIL_R := 0.22
const TRAIL_R_CHARGE := 0.28

const BOMB := {"cost_pct": 0.45, "speed": 11.0, "up": 4.5, "radius": 1.9, "dmg": 70.0, "fuse": 0.55}

const MODS := [
	{"n": "Padrão", "d": "Do jeito que sai da fábrica."},
	{"n": "Alcance+", "d": "+15% de alcance, −13% de cadência."},
	{"n": "Agilidade", "d": "+10% de velocidade, −12% de alcance."},
]
const FINISHES := [
	{"n": "Cromado", "c": Color("c9ccd3")}, {"n": "Grafite", "c": Color("45474f")},
	{"n": "Menta", "c": Color("7fd6b9")}, {"n": "Rosa", "c": Color("f29cc2")},
	{"n": "Madeira", "c": Color("a8744a")}, {"n": "Lilás", "c": Color("a993ec")},
]
const TANKS := [
	{"lv": 1, "cap": 100.0, "mul": 1.0, "unlock": 1},
	{"lv": 2, "cap": 115.0, "mul": 0.98, "unlock": 2},
	{"lv": 3, "cap": 130.0, "mul": 0.96, "unlock": 4},
	{"lv": 4, "cap": 145.0, "mul": 0.94, "unlock": 6},
	{"lv": 5, "cap": 160.0, "mul": 0.92, "unlock": 8},
]
const SKINS := [Color("f6d7c3"), Color("edc19b"), Color("d39a6c"), Color("a86f47"), Color("7b4a2d"), Color("4f2f1e")]
const HAIRS := [
	{"id": "repartido", "n": "Repartido"}, {"id": "longo", "n": "Longo"},
	{"id": "coques", "n": "Coques"}, {"id": "raspado", "n": "Raspado"},
]
const HAIRC := [Color("1e1a1a"), Color("4f3222"), Color("8f4a26"), Color("d9a752"), Color("e7e1d6"), Color("e48bb4"), Color("6fcdb0"), Color("a993ec"), Color("6b6f7c")]
const OUTFITS := [{"id": "camiseta", "n": "Camiseta"}, {"id": "moletom", "n": "Moletom"}, {"id": "bermuda", "n": "Bermuda"}]
const OUTC := [Color("2b2d42"), Color("f2f0ea"), Color("3a9b72"), Color("7a5cc7"), Color("d2456c"), Color("8a5a3c"), Color("565a66"), Color("c9bfa9")]
const ACCS := [{"id": "nada", "n": "Nenhum"}, {"id": "oculos", "n": "Óculos"}, {"id": "bone", "n": "Boné"}, {"id": "fones", "n": "Fones"}, {"id": "barba", "n": "Barba"}]
const BODIES := [{"id": "f", "n": "Feminino"}, {"id": "m", "n": "Masculino"}]

const BOT_NAMES := ["Ana", "Bia", "Caio", "Duda", "Enzo", "Fê", "Gabi", "Hugo", "Iara", "Juca", "Kaio", "Lia", "Malu", "Nico", "Otto", "Pri", "Rafa", "Sol", "Téo", "Vivi", "Yara", "Zeca", "Lu", "Davi", "Nina", "Ravi", "Bento", "Clara", "Igor", "Jade"]
const DIFF := [
	{"n": "Fácil", "err": 0.11, "react": 0.6, "vis": 0.85, "acc": 0.88},
	{"n": "Normal", "err": 0.055, "react": 0.34, "vis": 1.0, "acc": 1.0},
	{"n": "Difícil", "err": 0.025, "react": 0.18, "vis": 1.1, "acc": 1.0},
]
const DURS := [120, 180, 240]

## Arenas com simetria de três lados: os obstáculos de "sector" se repetem a cada 120 graus.
const MAPS := [
	{"name": "Praça das Fontes", "desc": "Praça redonda com uma fonte no meio.",
		"shape": "circle", "R": 17.0, "spawn_r": 14.6, "style": "praca",
		"center": [{"r": 0.0, "a": 0.0, "s": 2.0}],
		"sector": [{"r": 8.25, "a": 0.0, "s": 1.0}, {"r": 11.875, "a": 0.36, "s": 0.7}, {"r": 11.875, "a": -0.36, "s": 0.7}, {"r": 7.5, "a": 1.047, "s": 1.15}, {"r": 13.875, "a": 1.047, "s": 1.0}]},
	{"name": "Orla do Cais", "desc": "Cais de Porto Matiz: contêineres, rampas e mirantes.",
		"shape": "level", "level": "orla", "R": 40.5, "spawn_r": 34.6, "style": "porto", "center": [], "sector": []},
	{"name": "Jardim Suspenso", "desc": "Três ilhas ligadas por passarelas entre as árvores.",
		"shape": "lobes", "R": 8.375, "lobe_d": 11.75, "lobe_r": 7.5, "spawn_r": 15.5, "style": "jardim",
		"center": [{"r": 0.0, "a": 0.0, "s": 1.45}, {"r": 5.0, "a": 1.047, "s": 0.9}],
		"sector": [{"r": 7.3, "a": 0.42, "s": 0.85}, {"r": 7.3, "a": -0.42, "s": 0.85}, {"r": 10.5, "a": 0.0, "s": 0.75}, {"r": 14.375, "a": 0.36, "s": 0.7}, {"r": 14.375, "a": -0.36, "s": 0.7}]},
]

const STYLES := {
	# Paleta de cenário (saturação até 35%): nenhuma cor de time aparece no cenário.
	"praca": {"floor_a": Color("a49e95"), "floor_b": Color("98928a"), "grout": Color("6d6862"), "wall": Color("b9b2a6"), "trim": Color("e3dccf"), "skirt": Color("7d776f"), "style": 0},
	"porto": {"floor_a": Color("b3ada2"), "floor_b": Color("a7a196"), "grout": Color("857f75"), "wall": Color("6f5b49"), "trim": Color("d8cfc0"), "skirt": Color("4d4038"), "style": 0},
	"jardim": {"floor_a": Color("8a8f73"), "floor_b": Color("7d8461"), "grout": Color("5c6148"), "wall": Color("8a8f73"), "trim": Color("d8cbb3"), "skirt": Color("6b5a48"), "style": 2},
}

func base_ang(k: int) -> float:
	return -PI / 2.0 + k * TAU / 3.0


## Cópia da arma com o ajuste (mod) aplicado.
func weapon_for(wi: int, mod: int) -> Dictionary:
	var w: Dictionary = WEAPONS[clampi(wi, 0, WEAPONS.size() - 1)].duplicate(true)
	if mod == 1:
		w.range *= 1.15
		w.rate *= 0.87
	elif mod == 2:
		w.mob *= 1.1
		w.range *= 0.88
	return w


## Notas do Arsenal com o ajuste aplicado; "ch" marca o que subiu (+1) ou desceu (-1).
func weapon_stars(wi: int, mod: int) -> Dictionary:
	var st: Dictionary = WEAPONS[wi].st.duplicate()
	var ch := {}
	if mod == 1:
		st.alc += 1
		st.pow -= 1
		ch = {"alc": 1, "pow": -1}
	elif mod == 2:
		st.mob += 1
		st.alc -= 1
		ch = {"mob": 1, "alc": -1}
	return {"st": st, "ch": ch}


func level_info(xp: int) -> Dictionary:
	var l := 1
	var acc := 0
	var need := 150
	while xp >= acc + need and l < 50:
		acc += need
		l += 1
		need = 150 + 50 * (l - 1)
	return {"l": l, "into": xp - acc, "need": need}


func unlocked_tanks(xp: int) -> int:
	var l: int = level_info(xp).l
	var n := 0
	for t in TANKS:
		if t.unlock <= l:
			n += 1
	return n


func random_app(rng: RandomNumberGenerator) -> Dictionary:
	return {
		"body": BODIES[rng.randi() % BODIES.size()].id,
		"skin": rng.randi() % SKINS.size(),
		"hair": HAIRS[rng.randi() % HAIRS.size()].id,
		"hairc": rng.randi() % HAIRC.size(),
		"outfit": OUTFITS[rng.randi() % OUTFITS.size()].id,
		"outc": rng.randi() % OUTC.size(),
		"acc": "nada" if rng.randf() < 0.45 else ACCS[rng.randi() % ACCS.size()].id,
	}


func team_hex(k: int) -> String:
	return TEAMS[k].color.to_html(false)


func _ready() -> void:
	_setup_input()


func _setup_input() -> void:
	_action("move_forward", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("jump", [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_action("slide", [_key(KEY_SHIFT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_action("fire", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("sub", [_mouse(MOUSE_BUTTON_RIGHT), _key(KEY_Q), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("pause", [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	_action("scoreboard", [_key(KEY_TAB), _button(JOY_BUTTON_BACK)])


func _action(name: String, events: Array) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.25)
	for e in events:
		InputMap.action_add_event(name, e)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e


func _axis(axis: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


func _button(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e
