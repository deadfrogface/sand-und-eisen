class_name SeCameraRig
extends Node3D
## Kamera hinter dem Kämpfer: Maus/rechter Stick drehen; mit fixiertem Ziel (Lock-on) schwenkt sie so, dass Spieler und
## Gegner im Bild sind. Screen-Shake über „Trauma“ (klingt quadratisch ab).

var target: SeFighter
var lock: SeFighter
var yaw := 0.0
var pitch := -0.32
var dist := 6.5
var trauma := 0.0
var _pivot: Node3D
var _cam: Camera3D
var _noise := FastNoiseLite.new()
var _t := 0.0


func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.position.y = 1.5
	add_child(_pivot)
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 0, dist)
	_cam.fov = 62.0
	_pivot.add_child(_cam)
	_cam.make_current()
	_noise.frequency = 6.0


func add_trauma(a: float) -> void:
	trauma = clampf(trauma + a, 0.0, 1.0)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := e as InputEventMouseMotion
		yaw -= m.relative.x * 0.003
		pitch = clampf(pitch - m.relative.y * 0.002, -0.9, 0.15)


func _process(delta: float) -> void:
	if target == null:
		return
	_t += delta
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down") if InputMap.has_action("cam_left") else Vector2.ZERO
	# Kurve: feines Zielen bei wenig Ausschlag, schnell drehen bei vollem
	yaw -= stick.x * absf(stick.x) * 3.4 * delta
	pitch = clampf(pitch - stick.y * absf(stick.y) * 1.8 * delta, -0.9, 0.15)
	var focus := target.position
	if lock != null and lock.alive():
		var d := lock.position - target.position
		d.y = 0.0
		if d.length() > 0.5:
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z), clampf(6.0 * delta, 0.0, 1.0))
		focus = target.position.lerp(lock.position, 0.3)
	position = position.lerp(focus, clampf(10.0 * delta, 0.0, 1.0))
	rotation.y = yaw
	_pivot.rotation.x = pitch
	trauma = maxf(0.0, trauma - 1.6 * delta)
	var s := trauma * trauma
	_cam.h_offset = _noise.get_noise_2d(_t * 60.0, 0.0) * 0.4 * s
	_cam.v_offset = _noise.get_noise_2d(0.0, _t * 60.0) * 0.4 * s
	_cam.rotation.z = _noise.get_noise_2d(_t * 60.0, 99.0) * 0.06 * s


## Kamera-Drehung für die Laufrichtung des Spielers.
func move_yaw() -> float:
	return yaw
