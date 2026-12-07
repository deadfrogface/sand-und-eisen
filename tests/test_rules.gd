extends SeTestCase
## Spiel-Regeln außerhalb der Systeme: Input-Puffer.


func test_input_buffer() -> void:
	var b := SeInputBuffer.new()
	b.press("light", 1.0)
	check(not b.take("heavy", 1.1, 0.25), "andere Taste nicht")
	check(b.take("light", 1.2, 0.25), "kurz danach noch da")
	check(not b.take("light", 1.2, 0.25), "nur einmal")
	b.press("light", 1.0)
	check(not b.take("light", 1.5, 0.25), "zu alt")


func test_controller_layout() -> void:
	SeInput.setup()
	var found := {}
	for a: String in ["light", "heavy", "block", "dodge", "pickup", "grab", "throw", "lock", "appeal", "pause"]:
		var pad := false
		for e: InputEvent in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				pad = true
		found[a] = pad
		check(pad, "%s hat eine Controller-Taste" % a)
	var trig := false
	for e: InputEvent in InputMap.action_get_events("heavy"):
		if e is InputEventJoypadMotion and (e as InputEventJoypadMotion).axis == JOY_AXIS_TRIGGER_RIGHT:
			trig = true
	check(trig, "R2 = schwer")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_START
	b.pressed = true
	check(b.is_action("pause"), "Options = Pause")
	SeInput.note(b)
	check(SeInput.pad, "Controller erkannt")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	SeInput.note(k)
	check(not SeInput.pad, "Tastatur erkannt")


func test_quality_levels() -> void:
	check_eq(SeQuality.NAMES.size(), 3, "drei Stufen")
	check_eq(SeQuality.method_for(2), "forward_plus", "hoch = Forward+")
	check_eq(SeQuality.method_for(1), "mobile", "mittel = Mobile")
	var e := Environment.new()
	var sun := DirectionalLight3D.new()
	SeQuality.apply(null, e, sun, 1)
	check(not e.ssil_enabled and not e.volumetric_fog_enabled and not e.ssao_enabled, "mittel ohne teure Effekte")
	check_eq(sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "mittel 2 Schattenstufen")
	SeQuality.apply(null, e, sun, 2)
	check(e.ssao_enabled and e.volumetric_fog_enabled, "hoch mit allen Effekten")
	sun.free()
