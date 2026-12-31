class_name SeScore
extends Node
## „Puls der Ränge“ – zwei gleich lange Schleifen (16 Takte, 96 BPM).
## Beide beginnen im selben Mischblock. Die Gunst regelt die Trommeln stufenlos.

const FILE := "user://musik.cfg"
const THEME := "res://assets/audio/arena_theme.ogg"
const PULSE := "res://assets/audio/arena_pulse.ogg"

var arena: SeArena
var enabled := true
var _theme: AudioStreamPlayer
var _pulse: AudioStreamPlayer


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		enabled = bool(cfg.get_value("audio", "music", true))
	if not ResourceLoader.exists(THEME) or not ResourceLoader.exists(PULSE):
		return
	_theme = _track(THEME)
	_pulse = _track(PULSE)
	AudioServer.lock()
	_theme.play()
	_pulse.play()
	AudioServer.unlock()


func _track(path: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path) as AudioStreamOggVorbis
	player.volume_db = -60.0
	add_child(player)
	return player


func toggle() -> void:
	enabled = not enabled
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", enabled)
	cfg.save(FILE)
	if not enabled and _theme != null:
		_theme.volume_linear = 0.0
		_pulse.volume_linear = 0.0


func _process(delta: float) -> void:
	if not enabled or _theme == null:
		return
	var level := 0.22 if arena.result == "" else 0.08
	var strength := smoothstep(0.0, float(SeCrowd.cfg()["giftAt"]), arena.crowd.favor)
	if arena.crowd.boost_t > 0.0:
		strength = 1.0
	var blend := 1.0 - exp(-delta * 2.8)
	_theme.volume_linear = lerpf(_theme.volume_linear, level, blend)
	_pulse.volume_linear = lerpf(_pulse.volume_linear, level * strength, blend)


func stop() -> void:
	set_process(false)
	if _theme != null:
		_theme.stop()
		_pulse.stop()
