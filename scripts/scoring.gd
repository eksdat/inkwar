class_name Scoring
extends RefCounted
## Regras de pontuação do fim da partida: MVP, Mérito e experiência (XP).
## Não depende de cena nem de rede, para poder ser testado isoladamente (test/unit/test_scoring.gd).
## As fórmulas aparecem para o jogador na tela de resultado; mudar aqui muda lá.

# MVP: contribuição total (pintura, respingos, assistências).
const MVP_PAINT := 1.0
const MVP_SPLAT := 120.0
const MVP_ASSIST := 60.0
# Mérito: ajuda aos colegas (assistências, defesas, área retomada do adversário).
const MERIT_ASSIST := 90.0
const MERIT_DEFENSE := 120.0
const MERIT_RECLAIM := 0.6
# Experiência por partida.
const XP_MATCH := 80
const XP_PAINT_DIVISOR := 12.0
const XP_PAINT_CAP := 150
const XP_PLACE: Array[int] = [90, 45, 20]
const XP_AWARD := 50


static func mvp_score(st: Dictionary) -> float:
	return MVP_PAINT * float(st.paint) + MVP_SPLAT * float(st.spl) + MVP_ASSIST * float(st.ast)


static func merit_score(st: Dictionary) -> float:
	return MERIT_ASSIST * float(st.ast) + MERIT_DEFENSE * float(st["def"]) + MERIT_RECLAIM * float(st.rec)


## Escolhe o MVP e o Indicado por mérito entre as linhas do placar.
## Cada linha precisa de "pid", "paint", "mvp" e "mer".
## Empates: vence quem pintou mais; depois, o menor id (resultado estável em todos os computadores).
## O Mérito nunca é o MVP. Sem candidato, o id é -1.
static func pick_awards(rows: Array) -> Dictionary:
	var mvp_row: Dictionary = {}
	for r: Dictionary in rows:
		if mvp_row.is_empty() or _better(r, mvp_row, "mvp"):
			mvp_row = r
	var mer_row: Dictionary = {}
	for r: Dictionary in rows:
		if not mvp_row.is_empty() and int(r.pid) == int(mvp_row.pid):
			continue
		if mer_row.is_empty() or _better(r, mer_row, "mer"):
			mer_row = r
	return {
		"mvp": int(mvp_row.pid) if not mvp_row.is_empty() else -1,
		"mer": int(mer_row.pid) if not mer_row.is_empty() else -1,
	}


static func _better(a: Dictionary, b: Dictionary, key: String) -> bool:
	if float(a[key]) != float(b[key]):
		return float(a[key]) > float(b[key])
	if float(a.paint) != float(b.paint):
		return float(a.paint) > float(b.paint)
	return int(a.pid) < int(b.pid)


## Parcelas de experiência de uma partida, como pares [chave, valor].
## Chaves: "match", "paint", "place", "mvp", "merit". A tela de resultado traduz as chaves em textos.
static func xp_breakdown(paint: float, place: int, is_mvp: bool, is_merit: bool) -> Array:
	var out: Array = [
		["match", XP_MATCH],
		["paint", mini(XP_PAINT_CAP, roundi(paint / XP_PAINT_DIVISOR))],
		["place", XP_PLACE[clampi(place, 0, XP_PLACE.size() - 1)]],
	]
	if is_mvp:
		out.append(["mvp", XP_AWARD])
	if is_merit:
		out.append(["merit", XP_AWARD])
	return out


static func xp_total(parts: Array) -> int:
	var total := 0
	for it: Array in parts:
		total += int(it[1])
	return total
