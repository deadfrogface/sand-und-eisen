class_name SeInputBuffer
extends RefCounted
## Input-Puffer: Ein Tastendruck kurz vor Ende eines Angriffs geht nicht verloren, sondern löst danach aus (Kombos).

var _pressed: Dictionary = {}  # Aktion → Zeitpunkt


func press(action: String, now: float) -> void:
	_pressed[action] = now


## Wurde die Aktion in den letzten window Sekunden gedrückt? Dann verbrauchen.
func take(action: String, now: float, window: float) -> bool:
	if _pressed.has(action) and now - float(_pressed[action]) <= window:
		_pressed.erase(action)
		return true
	return false


func clear() -> void:
	_pressed.clear()
