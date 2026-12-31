class_name SeInput
extends RefCounted
## Tastenbelegung im Code (Tastatur, Maus, Controller), damit project.godot schlank bleibt.
## Tastatur: WASD rennen, Strg gehen, C springen, Maus Kamera, Links leicht, Rechts schwer, Shift blocken (+ Links = Schildstoß), Leertaste
## ausweichen, Tab/Mausrad-Klick Ziel, E aufheben, F packen, G werfen, Q anfeuern, Esc Pause, R nochmal.
## Controller (PlayStation-Belegung, Xbox entsprechend): linker Stick gehen/rennen, L3 springen, rechter Stick Kamera, R1 leicht, R2 schwer,
## L1 blocken, ○ ausweichen, ✕ aufheben (am Ende: nochmal), □ packen, △ werfen, R3 Ziel, L2 anfeuern, Options Pause.

const KEYS := {
	"move_forward": [KEY_W, JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [KEY_S, JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [KEY_A, JOY_AXIS_LEFT_X, -1.0],
	"move_right": [KEY_D, JOY_AXIS_LEFT_X, 1.0],
	"cam_left": [KEY_LEFT, JOY_AXIS_RIGHT_X, -1.0],
	"cam_right": [KEY_RIGHT, JOY_AXIS_RIGHT_X, 1.0],
	"cam_up": [KEY_UP, JOY_AXIS_RIGHT_Y, -1.0],
	"cam_down": [KEY_DOWN, JOY_AXIS_RIGHT_Y, 1.0],
}
## [Taste, Maustaste (−1 keine), Controller-Knopf (−1 keiner), Schultertaste als Achse (−1 keine)]
const BUTTONS := {
	"light": [KEY_J, MOUSE_BUTTON_LEFT, JOY_BUTTON_RIGHT_SHOULDER, -1],
	"heavy": [KEY_K, MOUSE_BUTTON_RIGHT, -1, JOY_AXIS_TRIGGER_RIGHT],
	"block": [KEY_SHIFT, -1, JOY_BUTTON_LEFT_SHOULDER, -1],
	"walk": [KEY_CTRL, -1, -1, -1],
	"jump": [KEY_C, -1, JOY_BUTTON_LEFT_STICK, -1],
	"dodge": [KEY_SPACE, -1, JOY_BUTTON_B, -1],
	"lock": [KEY_TAB, MOUSE_BUTTON_MIDDLE, JOY_BUTTON_RIGHT_STICK, -1],
	"pickup": [KEY_E, -1, JOY_BUTTON_A, -1],
	"throw": [KEY_G, -1, JOY_BUTTON_Y, -1],
	"grab": [KEY_F, -1, JOY_BUTTON_X, -1],
	"appeal": [KEY_Q, -1, JOY_BUTTON_DPAD_UP, JOY_AXIS_TRIGGER_LEFT],
	"restart": [KEY_R, -1, JOY_BUTTON_A, -1],
	"pause": [KEY_ESCAPE, -1, JOY_BUTTON_START, -1],
}

## true, wenn zuletzt der Controller benutzt wurde (Hinweise zeigen dann Controller-Symbole)
static var pad := false
## Geräte der beiden Spieler im Koop (KEYBOARD oder Controller-Nummer); leer = allein. Bleibt über einen Neustart.
static var party: Array[int] = []
static var _last_pad := 0

const ANY := -2  # allein: Tastatur und jeder Controller
const KEYBOARD := -1  # Tastatur und Maus


## Vorsatz der Aktionen eines Geräts: "" (alle), "kb_", "pad0_" …
static func prefix(device: int) -> String:
	return "" if device == ANY else ("kb_" if device == KEYBOARD else "pad%d_" % device)


## Von welchem Gerät kommt die Eingabe?
static func device_of(e: InputEvent) -> int:
	return e.device if e is InputEventJoypadButton or e is InputEventJoypadMotion else KEYBOARD


static func owns(device: int, e: InputEvent) -> bool:
	return device == ANY or device == device_of(e)


## Aktionen anlegen: für alle Geräte zusammen oder (Koop) für genau eines.
static func setup(device: int = ANY) -> void:
	var keys := device == ANY or device == KEYBOARD
	var pads := device != KEYBOARD
	var joy := -1 if device == ANY else device  # −1 = jeder Controller
	if device == ANY:
		_menu_button("ui_accept", JOY_BUTTON_A)
		_menu_button("ui_cancel", JOY_BUTTON_B)
	for a: String in KEYS:
		var k: Array = KEYS[a]
		var id := prefix(device) + a
		if InputMap.has_action(id):
			continue
		InputMap.add_action(id, 0.2)
		if keys:
			_bind_key(id, k[0])
		if pads:
			_bind_axis(id, k[1], k[2], joy)
	for a: String in BUTTONS:
		var b: Array = BUTTONS[a]
		var id := prefix(device) + a
		if InputMap.has_action(id):
			continue
		InputMap.add_action(id, 0.4)
		if keys:
			_bind_key(id, b[0])
		if keys and int(b[1]) >= 0:
			var m := InputEventMouseButton.new()
			m.device = -1
			m.button_index = b[1]
			InputMap.action_add_event(id, m)
		if pads and int(b[2]) >= 0:
			var jb := InputEventJoypadButton.new()
			jb.device = joy
			jb.button_index = b[2]
			InputMap.action_add_event(id, jb)
		if pads and int(b[3]) >= 0:
			_bind_axis(id, b[3], 1.0, joy)


## Godot belegt Bestätigen und Zurück in Menüs ab Werk nur mit der Tastatur.
static func _menu_button(id: String, button: JoyButton) -> void:
	var jb := InputEventJoypadButton.new()
	jb.device = -1
	jb.button_index = button
	if not InputMap.action_has_event(id, jb):
		InputMap.action_add_event(id, jb)


static func _bind_key(id: String, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.device = -1
	ev.physical_keycode = code
	InputMap.action_add_event(id, ev)


static func _bind_axis(id: String, axis: JoyAxis, value: float, joy: int) -> void:
	var j := InputEventJoypadMotion.new()
	j.device = joy
	j.axis = axis
	j.axis_value = value
	InputMap.action_add_event(id, j)


## Merkt sich das zuletzt benutzte Gerät (für die Hinweise).
static func note(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		pad = true
		_last_pad = e.device
	elif e is InputEventKey or e is InputEventMouseButton:
		pad = false


## Kurzes Rütteln am Controller des Spielers (allein: am zuletzt benutzten).
static func rumble(device: int, weak: float, strong: float, sec: float) -> void:
	var id := device
	if device == ANY:
		id = _last_pad if pad else KEYBOARD
	if id >= 0 and Input.get_connected_joypads().has(id):
		Input.start_joy_vibration(id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), sec)
