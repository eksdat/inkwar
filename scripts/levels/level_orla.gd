class_name LevelOrla
extends RefCounted
## Orla do Cais: cais de Porto Matiz para três times.
## Cada base fica numa plataforma alta na ponta de um setor de 120 graus; o setor é espelhado
## (lado esquerdo = lado direito) e repetido três vezes, então o mapa é igual para os três times.
##
## Coordenadas do setor: u = distância do centro na direção da base, v = lado (positivo à esquerda
## de quem olha da base para o centro). Medidas em metros. O personagem tem 1,30 m e pula 1,3 m.
##
## Tipos de bloco:
##   deck       madeira do cais (pinta em cima e nas laterais)
##   container  contêiner de 2,6 m (pinta em cima e nas laterais)
##   concrete   mureta ou laje de concreto (pinta)
##   crate      pilha de caixotes (pinta)
##   base       plataforma da base (pinta em cima; laterais de grade, não pinta, não dá para escalar)
##   metal      torre de metal do centro (não pinta)
## ramp: "+u" sobe na direção da base, "-u" sobe na direção do centro.

const SPAWN_U := 34.6
const SPAWN_H := 1.8

## u0, u1, v0, v1, altura, tipo, [rampa], [rotação em graus em volta do próprio centro]
## Três faixas por time: o corredor do meio (base -> mureta -> contêiner-mirante -> praça),
## e um flanco de cada lado (deque elevado -> muro alto de concreto -> contêiner girado na divisa).
const HALF := [
	# base: plataforma alta, com rampas dos dois lados e a frente aberta para pular
	[31.0, 38.4, 0.0, 6.5, SPAWN_H, "base"],
	[26.0, 31.0, 3.4, 6.2, SPAWN_H, "deck", "+u"],
	# mureta logo à frente da base (cobertura baixa, dá para pular)
	[24.0, 24.8, 0.0, 2.6, 1.0, "concrete"],
	# caixotes ao lado da saída
	[21.0, 23.0, 8.0, 10.0, 1.2, "crate"],
	[16.5, 18.0, 1.6, 3.2, 0.7, "crate"],
	# deque elevado no flanco (1,4 m), com rampa subindo do lado do centro
	[23.0, 29.0, 11.5, 16.5, 1.4, "deck"],
	[19.0, 23.0, 13.0, 16.0, 1.4, "deck", "+u"],
	# contêiner-mirante da faixa do meio, com rampa pelo lado da base
	[13.0, 15.6, 4.5, 11.0, 2.6, "container"],
	[15.6, 21.0, 8.6, 11.0, 2.6, "deck", "-u"],
	# muro alto de concreto separando a faixa do flanco (sobe quem pintar a parede)
	[11.0, 16.0, 14.0, 15.0, 2.2, "concrete"],
	# caixote baixo no caminho para o centro
	[9.0, 10.6, 7.0, 8.6, 1.0, "crate"],
	# praça do centro: laje de 1,2 m com rampa, e a pilha de contêineres no meio (pinta e escala)
	[0.0, 6.5, 0.0, 3.8, 1.2, "concrete"],
	[6.5, 9.5, 0.0, 1.8, 1.2, "concrete", "-u"],
	[0.0, 1.6, 0.0, 1.6, 3.8, "container"],
	# flanco: contêiner girado perto da divisa com o time vizinho, caixotes de apoio
	[18.0, 24.0, 17.0, 19.6, 2.6, "container", "", 25.0],
	[26.0, 28.0, 17.0, 19.0, 1.2, "crate"],
	# deque baixo na borda do cais
	[29.5, 33.0, 10.0, 13.5, 0.9, "deck"],
]

## Contorno do cais no setor (ângulo em graus a partir da direção da base, raio em metros).
const OUTLINE := [[0.0, 40.5], [12.0, 40.0], [24.0, 36.5], [40.0, 32.5], [60.0, 31.0]]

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
