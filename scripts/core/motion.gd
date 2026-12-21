class_name SeMotion
extends RefCounted
## Schrittweite auf dem Arenaboden und ballistischer Sprung. Bodenkontakt, Reichweite
## und Kamera beziehen sich immer auf den Fußpunkt, auch bei einem Treffer in der Luft.

var velocity := Vector3.ZERO
var height := 0.0
var air_time := 0.0
var landing := 0.0
var _rules: Dictionary = SeConfig.rules()["movement"]


func jump_duration() -> float:
	return float(_rules["jumpTime"])


func launch(direction: Vector3, speed: float) -> void:
	air_time = jump_duration()
	landing = 0.0
	if direction.length_squared() > 0.0:
		velocity = direction * speed


## Der Flugbogen läuft auch bei Unterbrechung durch Taumeln oder Tod zu Ende.
func step(delta: float, desired: Vector3, grounded_control: bool) -> void:
	landing = maxf(0.0, landing - delta / float(_rules["landingTime"]))
	if air_time > 0.0:
		air_time = maxf(0.0, air_time - delta)
		var u := air_time / jump_duration()
		height = 4.0 * float(_rules["jumpHeight"]) * u * (1.0 - u)
		if air_time <= 0.0:
			landing = 1.0
		velocity = velocity.move_toward(desired, float(_rules["airControl"]) * delta)
	elif grounded_control:
		var brake := desired.length_squared() < velocity.length_squared() or velocity.dot(desired) < 0.0
		var rate := float(_rules["braking"] if brake else _rules["acceleration"])
		velocity = velocity.move_toward(desired, rate * delta)
	else:
		# Ausweichschritt, Treffer und Griff haben ihre eigenen Bewegungsregeln.
		velocity = desired


## Drehung um Y. Bei exakt 180° bleibt ein Vektor-Slerp sonst auf der Stelle.
static func turn(current: Vector3, target: Vector3, rate: float, delta: float) -> Vector3:
	var angle := current.signed_angle_to(target, Vector3.UP)
	return current.rotated(Vector3.UP, angle * (1.0 - exp(-rate * delta))).normalized()
