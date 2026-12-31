class_name SeCameraRig
extends Node3D
## Kamera hinter dem Kämpfer: Maus/rechter Stick drehen; mit fixiertem Ziel (Lock-on) schwenkt sie so, dass Spieler und
## Gegner im Bild sind. Screen-Shake über „Trauma“ (klingt quadratisch ab). Die Kamera bleibt innerhalb der Arenawand
## (bound): am Rand rückt sie näher an den Kämpfer, statt durch Wand und Publikum zu fahren.

var target: SeFighter
var lock: SeFighter
var device := SeInput.ANY
var yaw := 0.0
var pitch := -0.32
var dist := 6.5
## Radius, den die Kamera nicht verlassen darf (0 = keine Grenze)
var bound := 0.0
var _cur := 6.5
var _tilt := -0.32
var trauma := 0.0
var shake_enabled := true
const SETTINGS := "user://kamera.cfg"
var _pivot: Node3D
var _cam: Camera3D
var _noise := FastNoiseLite.new()
var _t := 0.0
var _zoom := 0.0  # Grad enger, klingt ab


func _ready() -> void:
	_pivot = Node3D.new()
	# Die Titelkamera kann nach dem ersten Prozessdurchlauf umschalten.
	# Der erste sichtbare Frame muss bereits die Spielperspektive zeigen.
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		shake_enabled = bool(cfg.get_value("camera", "shake", true))
	rotation.y = yaw
	_cur = dist
	_tilt = pitch
	_pivot.position.y = 1.5
	_pivot.rotation.x = _tilt
	add_child(_pivot)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 0, dist)
	_cam.fov = 62.0
	_pivot.add_child(_cam)
	_cam.make_current()
	_noise.frequency = 6.0


func toggle_shake() -> void:
	shake_enabled = not shake_enabled
	if not shake_enabled:
		trauma = 0.0
		_cam.h_offset = 0.0
		_cam.v_offset = 0.0
		_cam.rotation.z = 0.0
	var cfg := ConfigFile.new()
	cfg.set_value("camera", "shake", shake_enabled)
	cfg.save(SETTINGS)


func add_trauma(a: float) -> void:
	if not shake_enabled:
		return
	trauma = clampf(trauma + a, 0.0, 1.0)


## Kurz heranfahren (schwere Treffer, Rundensieg). Folgt dem Schalter für Kamerawackeln.
func kick(degrees: float) -> void:
	if shake_enabled:
		_zoom = maxf(_zoom, degrees)


## Mausbewegung des Spielers, dem die Kamera gehört.
func look(m: InputEventMouseMotion) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if lock == null:
			yaw -= m.relative.x * 0.003
		pitch = clampf(pitch - m.relative.y * 0.002, -0.9, 0.15)


func _process(delta: float) -> void:
	if target == null:
		return
	_t += delta
	var id := SeInput.prefix(device)
	var stick := Input.get_vector(id + "cam_left", id + "cam_right", id + "cam_up", id + "cam_down") if InputMap.has_action(id + "cam_left") else Vector2.ZERO
	# Kurve: feines Zielen bei wenig Ausschlag, schnell drehen bei vollem
	if lock == null:
		yaw -= stick.x * absf(stick.x) * 3.4 * delta
	pitch = clampf(pitch - stick.y * absf(stick.y) * 1.8 * delta, -0.9, 0.15)
	var focus := target.position
	if lock != null and lock.alive():
		var d := lock.position - target.position
		d.y = 0.0
		if d.length() > 0.5:
			# Nah am Ziel über die Schulter blicken, damit beide Silhouetten frei bleiben.
			var shoulder := 0.52 * (1.0 - smoothstep(2.5, 6.0, d.length()))
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z) + shoulder, 1.0 - exp(-6.0 * delta))
		focus = target.position + d.limit_length(4.0) * 0.24
	position = position.lerp(focus, 1.0 - exp(-10.0 * delta))
	rotation.y = yaw
	# Abstand zur Wand auf dem Boden messen. Ist der Rücken an der Wand,
	# wandert der Blickpunkt nach vorn. So bleiben Kopf und Gegner im Bild.
	var space := dist
	if bound > 0.0:
		space = reach(Vector2(position.x, position.z), Vector2(sin(yaw), cos(yaw)), bound, dist)
	var shift := maxf(0.0, 1.7 - space)
	_pivot.position.z = -shift
	var tilt := lerpf(-1.22, pitch, smoothstep(0.6, dist, space))
	_tilt = tilt if tilt < _tilt else lerpf(_tilt, tilt, 1.0 - exp(-3.0 * delta))
	_pivot.rotation.x = _tilt
	# Mit dem tatsächlich geglätteten Winkel rechnen, auch nach rascher Kameradrehung.
	var want := minf(dist, (space + shift) / cos(_tilt))
	# an die Wand heran schnell, zurück weich
	_cur = want if want < _cur else lerpf(_cur, want, clampf(3.0 * delta, 0.0, 1.0))
	_cam.position.z = _cur
	_zoom *= exp(-4.5 * delta)
	_cam.fov = 62.0 - _zoom
	trauma = maxf(0.0, trauma - 1.6 * delta)
	var s := trauma * trauma
	_cam.h_offset = _noise.get_noise_2d(_t * 60.0, 0.0) * 0.4 * s
	_cam.v_offset = _noise.get_noise_2d(0.0, _t * 60.0) * 0.4 * s
	_cam.rotation.z = _noise.get_noise_2d(_t * 60.0, 99.0) * 0.06 * s


## Wie weit die Kamera von p aus in Richtung d (waagerecht) zurück darf, ohne den Kreis mit Radius r zu verlassen.
static func reach(p: Vector2, d: Vector2, r: float, most: float) -> float:
	var a := d.length_squared()
	var c := p.length_squared() - r * r
	if c >= 0.0:
		return 1.2
	if a < 0.000001:
		return most
	var b := 2.0 * p.dot(d)
	var t := (-b + sqrt(b * b - 4.0 * a * c)) / (2.0 * a)
	return clampf(t, 0.0, most)


## Diese Kamera wieder zur aktiven machen (nach freien Kameras in Werkzeugen).
func make_current_cam() -> void:
	_cam.make_current()


func lens() -> Camera3D:
	return _cam


## Kamera-Drehung für die Laufrichtung des Spielers.
func move_yaw() -> float:
	if target != null and lock != null and lock.alive():
		var d := lock.position - target.position
		if d.length_squared() > 0.001:
			return atan2(-d.x, -d.z)
	return yaw
