extends SceneTree
## Eingaben und tatsächliche Spielszene. Separates Benutzerverzeichnis für die lokale
## Spieltest-CSV verwenden. godot --headless --fixed-fps 60 -s res://tools/controls_smoke.gd

var a: SeArena
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_test")


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print(("PASS  " if ok else "FAIL  "), label)


func key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func pad(button: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func wait_ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _test() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	a = current_scene as SeArena
	await wait_ticks(12)
	expect(a.entrance != null and a.time == 0.0, "Arena wartet auf Start")
	key(KEY_ESCAPE, true)
	await process_frame
	key(KEY_ESCAPE, false)
	expect(paused and a.pause_menu.visible, "Menü vor dem ersten Kampf")
	key(KEY_ESCAPE, true)
	await process_frame
	key(KEY_ESCAPE, false)
	await wait_ticks(3)
	expect(not paused and a.time == 0.0 and a.entrance != null, "Zurück zum Titel ohne Kampfstart")
	key(KEY_ENTER, true)
	await wait_ticks(2)
	key(KEY_ENTER, false)
	await wait_ticks(22)
	expect(a.entrance == null and a.time > 0.0, "Enter startet den Kampf")
	var p := a.player
	expect(p.body is SeRig, "Tripo-Rig und Ausrüstung geladen")
	await wait_ticks(4)
	key(KEY_W, true)
	key(KEY_CTRL, true)
	await wait_ticks(12)
	expect(absf(p.motion.velocity.length() - 1.9) < 0.02, "Gehen mit Strg")
	key(KEY_CTRL, false)
	await wait_ticks(12)
	expect(absf(p.motion.velocity.length() - 5.5) < 0.02, "Rennen")
	key(KEY_TAB, true)
	await wait_ticks(2)
	key(KEY_TAB, false)
	var lock := a.seats[0].lock
	expect(lock != null, "Ziel fixiert")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await wait_ticks(2)
	expect(a.seats[0].lock != lock and a.seats[0].lock != null, "Ziel mit Rad gewechselt")
	key(KEY_W, false)
	pad(JOY_BUTTON_LEFT_STICK, true)
	await wait_ticks(3)
	pad(JOY_BUTTON_LEFT_STICK, false)
	expect(p.state == SeFighter.JUMP and SeInput.pad, "L3 springt und zeigt Controllerhinweise")
	await wait_ticks(34)
	expect(p.motion.height == 0.0, "Landung")
	key(KEY_SHIFT, true)
	await wait_ticks(4)
	expect(p.state == SeFighter.BLOCK, "Shift hebt Schild")
	key(KEY_J, true)
	await wait_ticks(2)
	key(KEY_J, false)
	key(KEY_SHIFT, false)
	expect(p.attack_kind == "bash", "Schildstoß")
	key(KEY_ESCAPE, true)
	await process_frame
	key(KEY_ESCAPE, false)
	var freeze := a.time
	await wait_ticks(3)
	expect(paused and a.pause_menu.visible and a.time == freeze, "Pause friert den Kampf ein")
	var shake := a.cam.shake_enabled
	a.pause_menu._toggle_shake()
	a.cam.add_trauma(0.7)
	expect(a.cam.shake_enabled != shake and (a.cam.trauma > 0.0) == a.cam.shake_enabled, "Kamerawackeln schaltbar")
	var on := a.score.enabled
	a.pause_menu._toggle_music()
	expect(a.score.enabled != on, "Musik schaltbar")
	key(KEY_ESCAPE, true)
	await process_frame
	key(KEY_ESCAPE, false)
	await wait_ticks(3)
	expect(not paused and a.time > freeze, "Kampf geht weiter")
	a.seats[0].buffer.press("heavy", a.time)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var lost_focus := a.time
	await wait_ticks(4)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	expect(paused and a.time == lost_focus and a.pause_menu.visible, "Fensterwechsel pausiert bis zur Bestätigung")
	expect(not a.seats[0].buffer.take("heavy", a.time, 0.25), "kein gepufferter Angriff nach Fensterwechsel")
	a.pause_menu.close()
	for i in 7200:
		if a.result != "":
			break
		await physics_frame
	await process_frame
	await process_frame
	expect(a.result == "lost" and a.hud._end.visible, "Ende nach Angriff der Gegner")
	await wait_ticks(90)
	key(KEY_R, true)
	await wait_ticks(4)
	key(KEY_R, false)
	var next := current_scene as SeArena
	expect(not is_instance_valid(a) and next != null and next.entrance == null and next.result == "", "Neustart ohne Titel")
	if next != null:
		expect(next.cam.shake_enabled != shake, "Kameraeinstellung bleibt nach Neustart erhalten")
		if next.cam.shake_enabled != shake:
			next.cam.toggle_shake()
		expect(next.score.enabled != on, "Musikauswahl bleibt nach Neustart erhalten")
		if next.score.enabled != on:
			next.score.toggle()
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		await process_frame
		expect(next.pause_menu._closing and paused, "Schließen stoppt die Arena vor der Abblende")
	print(checks, " Tests, ", failed, " Fehler")
	if failed > 0:
		quit(1)
		return
	# Der Mixer läuft auch bei --fixed-fps in Echtzeit. Der Menüablauf selbst
	# muss den Test innerhalb weniger Bilder über SceneTree.quit beenden.
	for i in 45:
		OS.delay_msec(16)
		await process_frame
	push_error("Schließen hat das Spiel nicht beendet")
	quit(1)
