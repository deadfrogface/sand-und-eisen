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


static func setup() -> void:
	for a: String in KEYS:
		var k: Array = KEYS[a]
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.2)
		var ev := InputEventKey.new()
		ev.physical_keycode = k[0]
		InputMap.action_add_event(a, ev)
		var j := InputEventJoypadMotion.new()
		j.axis = k[1]
		j.axis_value = k[2]
		InputMap.action_add_event(a, j)
	for a: String in BUTTONS:
		var b: Array = BUTTONS[a]
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.4)
		var ev := InputEventKey.new()
		ev.physical_keycode = b[0]
		InputMap.action_add_event(a, ev)
		if int(b[1]) >= 0:
			var m := InputEventMouseButton.new()
			m.button_index = b[1]
			InputMap.action_add_event(a, m)
		if int(b[2]) >= 0:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b[2]
			InputMap.action_add_event(a, jb)
		if int(b[3]) >= 0:
			var ja := InputEventJoypadMotion.new()
			ja.axis = b[3]
			ja.axis_value = 1.0
			InputMap.action_add_event(a, ja)


## Merkt sich das zuletzt benutzte Gerät (für die Hinweise).
static func note(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		pad = true
	elif e is InputEventKey or e is InputEventMouseButton:
		pad = false


## Kurzes Rütteln am Controller (nur wenn er gerade benutzt wird).
static func rumble(weak: float, strong: float, sec: float) -> void:
	if pad and not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(Input.get_connected_joypads()[0], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), sec)
