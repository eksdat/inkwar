class_name InkDrips
extends Node
## Tinta escorrendo pelas paredes.
##
## O servidor decide cada escorrido (parede, posição, largura, comprimento e time) e manda para
## todos; cada máquina anima a descida pintando o atlas de paredes, então o desenho final é igual
## em todo mundo. Quando o escorrido chega ao chão, o servidor faz uma poça pequena ali (tinta de
## chão conta ponto, por isso só o servidor pinta o chão).
##
## Os escorridos nascem de dois jeitos: tiro que bate na parede, e tinta que cai perto da borda
## de cima de um bloco (contêiner, mureta, caixote) e escorre pela lateral.

const SPEED_START := 1.1   # m/s no começo; vai freando até SPEED_END
const SPEED_END := 0.22
const MAX_ACTIVE := 512

var game = null
var active: Array = []      # {fi, s, y, w, len, team, done, wob, ph}
var _puddles: Array = []    # só no servidor: {t, x, z, y, team, pid}


func _process(delta: float) -> void:
	var paint = game.paint
	for i in range(active.size() - 1, -1, -1):
		var d: Dictionary = active[i]
		var prog: float = d.done / maxf(0.01, d.len)
		var v := lerpf(SPEED_START, SPEED_END, clampf(prog, 0.0, 1.0))
		var step := minf(v * delta, d.len - d.done)
		var y0: float = d.y - d.done
		d.done += step
		var y1: float = d.y - d.done
		# pinta o trecho percorrido: gotas a cada meia largura, com um leve zigue-zague
		var w: float = d.w * (1.0 - 0.35 * prog)
		var n := maxi(1, int(ceil((y0 - y1) / maxf(0.02, w * 0.5))))
		for k in n:
			var yy := lerpf(y0, y1, float(k + 1) / n)
			var sx: float = d.s + sin((d.y - yy) * 7.0 + d.ph) * d.wob
			paint.wall_stamp(d.fi, sx, yy, w, d.team)
		if d.done >= d.len - 0.001:
			# gota maior no fim do escorrido
			paint.wall_stamp(d.fi, d.s + sin(d.len * 7.0 + d.ph) * d.wob, y1, d.w * 1.25, d.team)
			active.remove_at(i)
	if not _puddles.is_empty():
		for i in range(_puddles.size() - 1, -1, -1):
			var p: Dictionary = _puddles[i]
			p.t -= delta
			if p.t <= 0.0:
				game.queue_stamp(p.x, p.z, 0.28, p.team, p.pid, p.y)
				_puddles.remove_at(i)


## Recebe escorridos do servidor: [fi, s, y_topo, largura, comprimento, time] por item.
func add_batch(data: PackedFloat32Array) -> void:
	var i := 0
	while i + 6 <= data.size():
		if active.size() >= MAX_ACTIVE:
			active.remove_at(0)
		var fi := int(data[i])
		active.append({"fi": fi, "s": data[i + 1], "y": data[i + 2], "w": data[i + 3], "len": data[i + 4], "team": int(data[i + 5]), "done": 0.0, "wob": data[i + 3] * 0.35, "ph": data[i + 1] * 3.1})
		i += 6


## Servidor: agenda a poça na base da parede para quando o escorrido chegar lá.
func schedule_puddle(fi: int, s: float, y_top: float, length: float, team: int, pid: int) -> void:
	var f: Dictionary = game.paint.faces[fi]
	var base: Vector2 = (f.c as Vector2) + (f.t as Vector2) * s + (f.n as Vector2) * 0.22
	# tempo aproximado da descida (velocidade média entre o começo e o fim)
	var t := length / ((SPEED_START + SPEED_END) * 0.5)
	_puddles.append({"t": t, "x": base.x, "z": base.y, "y": game.paint.surface_height(base.x, base.y), "team": team, "pid": pid})
