class_name LevelPraca
extends RefCounted
## Praça das Fontes: praça redonda de calçadão em ondas, com uma fonte de três andares no meio.
## Mesmo formato da Orla do Cais: um setor de 120 graus por time, espelhado e repetido três vezes.
## Coordenadas: u = distância do centro na direção da base, v = lado. Medidas em metros.
##
## Tipos: stone (granito: pinta e escala), planter (canteiro com grama em cima), hedge (cerca viva),
## container (banca de jornal), base (plataforma da base).

const SPAWN_U := 32.0
const SPAWN_H := 1.5

## u0, u1, v0, v1, altura, tipo, [rampa], [rotação em graus]
const HALF := [
	# base: terraço de pedra com uma rampa larga no meio e a frente aberta para pular
	[28.5, 35.5, 0.0, 6.0, SPAWN_H, "base"],
	[24.5, 28.5, 0.0, 2.2, SPAWN_H, "stone", "+u"],
	# canteiros dos dois lados da saída da base
	[21.0, 23.5, 5.0, 9.0, 0.8, "planter"],
	# cerca viva baixa à frente (cobertura, dá para pular)
	[13.5, 15.0, 1.5, 4.0, 1.0, "hedge"],
	# muro de granito separando o corredor do meio do flanco (sobe quem pintar)
	[12.0, 17.0, 7.0, 8.0, 2.0, "stone"],
	# banca de jornal: mirante com rampa de pedra pelo lado da base
	[16.5, 19.0, 9.5, 12.5, 2.4, "container"],
	[19.0, 24.0, 10.5, 12.5, 2.4, "stone", "-u"],
	# terraço do flanco (1,2 m) com rampa subindo do lado do centro
	[22.0, 28.0, 13.5, 18.0, 1.2, "stone"],
	[18.5, 22.0, 14.0, 17.0, 1.2, "stone", "+u"],
	# canteiros soltos no meio do caminho
	[8.0, 10.5, 9.5, 12.5, 0.8, "planter"],
	[17.0, 18.6, 2.6, 4.2, 0.7, "planter"],
	# fonte: bacia (0,7 m), segundo andar (1,6 m) e coluna (3 m), com rampa até a bacia
	[0.0, 5.0, 0.0, 2.9, 0.7, "stone"],
	[5.0, 7.0, 0.0, 1.4, 0.7, "stone", "-u"],
	[0.0, 2.6, 0.0, 1.5, 1.6, "stone"],
	[0.0, 1.0, 0.0, 0.6, 3.0, "stone"],
	# canteiro grande na divisa entre dois times
	[20.0, 23.5, 19.0, 22.0, 0.8, "planter"],
	# bancos de pedra perto da borda
	[29.5, 30.7, 10.5, 13.5, 0.55, "stone"],
]

## Contorno (ângulo a partir da direção da base, raio): quase um círculo.
const OUTLINE := [[0.0, 37.5], [15.0, 37.0], [30.0, 35.8], [45.0, 34.6], [60.0, 34.2]]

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
