class_name LevelJardim
extends RefCounted
## Jardim Suspenso: terraços de grama em alturas diferentes, ligados por pontes e rampas de madeira,
## com cercas vivas como paredes. Mesmo formato da Orla do Cais (setor espelhado, repetido três vezes).
## Coordenadas: u = distância do centro na direção da base, v = lado. Medidas em metros.
##
## Tipos: planter (terraço: pedra dos lados, grama em cima), hedge (cerca viva: pinta e escala),
## deck (ponte e rampa de madeira), stone (pedra), base (plataforma da base).

const SPAWN_U := 33.0
const SPAWN_H := 1.8

## u0, u1, v0, v1, altura, tipo, [rampa], [rotação em graus]
const HALF := [
	# base: plataforma alta com rampas de madeira dos dois lados
	[29.5, 36.5, 0.0, 6.2, SPAWN_H, "base"],
	[25.0, 29.5, 3.6, 6.0, SPAWN_H, "deck", "+u"],
	# cerca viva baixa na frente da base
	[21.0, 22.0, 0.0, 3.0, 1.1, "hedge"],
	# terraço alto do corredor do meio (2,2 m) com rampa de madeira pelo lado da base
	[12.5, 17.0, 3.0, 9.0, 2.2, "planter"],
	[17.0, 22.5, 6.5, 9.0, 2.2, "deck", "-u"],
	# terraço do flanco (1,2 m) com rampa subindo do lado do centro
	[20.0, 27.0, 11.0, 16.0, 1.2, "planter"],
	[16.0, 20.0, 12.0, 15.0, 1.2, "deck", "+u"],
	# cerca viva alta separando o corredor do flanco
	[10.0, 15.0, 12.0, 13.0, 2.0, "hedge"],
	# passarela de madeira elevada perto da divisa entre dois times
	[16.0, 22.0, 17.5, 19.5, 1.2, "deck", "", 30.0],
	# canteiros baixos de cobertura
	[7.0, 8.6, 6.5, 8.1, 0.7, "planter"],
	[24.0, 25.6, 18.0, 19.6, 0.7, "planter"],
	# jardim do centro: canteiro elevado (1 m) com rampa de pedra e uma árvore podada no meio
	[0.0, 6.0, 0.0, 3.5, 1.0, "planter"],
	[6.0, 8.5, 0.0, 1.6, 1.0, "stone", "-u"],
	[0.0, 1.2, 0.0, 1.2, 3.2, "hedge"],
]

## Contorno (ângulo a partir da direção da base, raio).
const OUTLINE := [[0.0, 39.0], [14.0, 38.5], [26.0, 35.0], [42.0, 31.5], [60.0, 30.5]]

static func sector_blocks() -> Array:
	var out := []
	for b in HALF:
		if float(b[2]) == 0.0:
			# bloco que encosta no eixo: vira um bloco só, dos dois lados
			var m: Array = b.duplicate()
			m[2] = -float(b[3])
			out.append(m)
		else:
			out.append(b)
			var m2: Array = b.duplicate()
			m2[2] = -float(b[3])
			m2[3] = -float(b[2])
			if m2.size() > 7:
				m2[7] = -float(b[7])
			out.append(m2)
	return out
