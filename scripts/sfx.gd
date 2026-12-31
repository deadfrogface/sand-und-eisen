extends Node
## Platzhalter-Klänge, im Code erzeugt (kein Download, keine KI): Schwung, Treffer, Block, Parade, Bruch, Jubel.
## Jeder Klang mit leichter Tonhöhen-Variation. Echte Aufnahmen (OGG) ersetzen das später.

const RATE := 22050
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	_streams["step"] = _footfall(0.21, 0.19)
	_streams["land"] = _footfall(0.36, 0.59)
	_streams["sweep"] = _make(0.25, func(t: float, k: float) -> float:
		return (sin(t * TAU * (190.0 - k * 76.0)) * 0.11 + randf_range(-0.45, 0.45)) * pow(sin(k * PI), 2.0))
	_streams["swing"] = _make(0.16, func(_t: float, k: float) -> float: return randf_range(-1, 1) * sin(k * PI) * 0.35)
	_streams["hit"] = _make(0.14, func(t: float, k: float) -> float: return (sin(t * TAU * 90.0) * 0.8 + randf_range(-1, 1) * 0.5) * pow(1.0 - k, 3.0))
	_streams["block"] = _make(0.28, func(t: float, k: float) -> float: return (sin(t * TAU * 640.0) + sin(t * TAU * 1310.0) * 0.6 + sin(t * TAU * 1970.0) * 0.3) * pow(1.0 - k, 4.0) * 0.4)
	_streams["parry"] = _make(0.45, func(t: float, k: float) -> float: return (sin(t * TAU * 1500.0) + sin(t * TAU * 2260.0) * 0.5) * pow(1.0 - k, 2.0) * 0.35)
	_streams["break"] = _make(0.38, func(t: float, k: float) -> float: return randf_range(-1, 1) * (0.6 if fmod(t * 40.0, 1.0) < 0.5 else 0.2) * (1.0 - k))
	_streams["cheer"] = _make(1.3, func(t: float, k: float) -> float: return randf_range(-1, 1) * sin(k * PI) * 0.25 * (0.7 + 0.3 * sin(t * 23.0)))
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## Kurzer dumpfer Auftritt, dann das Reiben des Sands. Einmal beim Laden erzeugt.
func _footfall(duration: float, gain: float) -> AudioStreamWAV:
	return _make(duration, func(t: float, k: float) -> float:
		var step := sin(TAU * t * (107.0 - 57.0 * k)) * exp(-k * 9.0)
		var sand := randf_range(-1.0, 1.0) * (0.32 * exp(-k * 4.0) + 0.19 * exp(-absf(k - 0.38) * 13.0))
		return (step + sand) * gain * smoothstep(0.0, 0.01, k))


func _make(len: float, f: Callable) -> AudioStreamWAV:
	var n := int(len * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var v: float = f.call(t, float(i) / n)
		prev = lerpf(prev, v, 0.5)  # leichter Tiefpass
		data.encode_s16(i * 2, int(clampf(prev, -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s


func play(id: String) -> void:
	if not _streams.has(id):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.pitch_scale = randf_range(0.88, 1.12)
	p.volume_db = -4.0 if id == "cheer" else 0.0
	p.play()


func stop_all() -> void:
	for p in _players:
		p.stop()
