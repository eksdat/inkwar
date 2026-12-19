extends Node
## Efeitos sonoros gerados por código (sem arquivos de áudio).
## Troque por sons gravados quando tiver um designer de som: basta preencher "sounds" com AudioStreams.

const RATE := 22050

var sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _last := {}


func _ready() -> void:
	sounds.shoot = _make(0.09, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * exp(-t * 45.0) * 0.55)
	sounds.lob = _make(0.22, func(t: float, r: RandomNumberGenerator) -> float:
		return sin(TAU * (260.0 + 500.0 * t) * t) * exp(-t * 12.0) * 0.4 + (r.randf() * 2.0 - 1.0) * exp(-t * 30.0) * 0.25)
	sounds.splat = _make(0.25, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.5 * (0.5 + 0.5 * sin(TAU * 90.0 * t)))
	sounds.hit = _make(0.16, func(t: float, r: RandomNumberGenerator) -> float:
		return sin(TAU * 180.0 * t * (1.0 - t)) * exp(-t * 20.0) * 0.6 + (r.randf() * 2.0 - 1.0) * exp(-t * 40.0) * 0.2)
	sounds.mark = _make(0.06, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * 1150.0 * t) * exp(-t * 50.0) * 0.35)
	sounds.ko = _make(0.3, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * (330.0 + 700.0 * t) * t) * exp(-t * 7.0) * 0.45)
	sounds.out = _make(0.45, func(t: float, r: RandomNumberGenerator) -> float:
		return (sin(TAU * (200.0 - 160.0 * t) * t) * 0.4 + (r.randf() * 2.0 - 1.0) * 0.25) * exp(-t * 6.0))
	sounds.boom = _make(0.5, func(t: float, r: RandomNumberGenerator) -> float:
		return (r.randf() * 2.0 - 1.0) * exp(-t * 7.0) * 0.7 * (0.6 + 0.4 * sin(TAU * 55.0 * t)))
	sounds.tick = _make(0.09, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * 760.0 * t) * exp(-t * 30.0) * 0.4)
	sounds.go = _make(0.32, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * (1180.0 + 400.0 * t) * t) * exp(-t * 8.0) * 0.4)
	sounds.empty = _make(0.08, func(t: float, _r: RandomNumberGenerator) -> float:
		return sign(sin(TAU * 150.0 * t)) * exp(-t * 35.0) * 0.18)
	sounds.click = _make(0.04, func(t: float, _r: RandomNumberGenerator) -> float:
		return sin(TAU * 900.0 * t) * exp(-t * 90.0) * 0.3)
	sounds.win = _make(0.9, func(t: float, _r: RandomNumberGenerator) -> float:
		var notes := [523.25, 659.25, 783.99, 1046.5]
		var i := mini(int(t / 0.13), 3)
		var lt := t - i * 0.13
		return sin(TAU * notes[i] * t) * exp(-lt * 6.0) * 0.35)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func _make(dur: float, f: Callable) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var v: float = clampf(f.call(float(i) / RATE, rng), -1.0, 1.0)
		var fade := minf(1.0, float(n - i) / (RATE * 0.01))
		bytes.encode_s16(i * 2, int(v * fade * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	return s


## Toca um som. "gap" evita repetir o mesmo som rápido demais.
func play(sname: String, vol_db := 0.0, pitch := 1.0, gap := 0.0) -> void:
	if not sounds.has(sname):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if gap > 0.0 and now - float(_last.get(sname, -9.0)) < gap:
		return
	_last[sname] = now
	for p in _pool:
		if not p.playing:
			p.stream = sounds[sname]
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return
