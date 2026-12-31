extends SceneTree
## Koop in der echten Spielszene: am Titel zu zweit anmelden (Tastatur + Controller 0), getrennte Eingaben, Aufhelfen,
## Gaben nacheinander, abgezogener Controller, Neustart, zurück zum Titel. Mit Fenster Bilder in tools/.out/ (40_…).
## godot --fixed-fps 60 -s res://tools/coop_smoke.gd · eigenes Benutzerverzeichnis (APPDATA) verwenden.

const OUT := "res://tools/.out/"
var a: SeArena
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_test")


func expect(ok: bool, label: String) -> void:
	checks += 1
	failed += int(not ok)
	print(("PASS  " if ok else "FAIL  "), label)


func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	send(ev)


func pad(button: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = down
	send(ev)


func stick(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	send(ev)


func tap(code: Key) -> void:
	key(code, true)
	await ticks(3)
	key(code, false)
	await ticks(2)


func press(button: JoyButton) -> void:
	pad(button, true)
	await ticks(3)
	pad(button, false)
	await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + id + ".png")


func far() -> void:
	for e in a.enemies:
		e.position = Vector3(0, 0, -11)
		e.stagger(3.0)


func _test() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	a = current_scene as SeArena
	await ticks(30)
	await shot("40_titel")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	expect(a.entrance != null and SeInput.party.is_empty(), "Zu zweit gewählt: wartet auf Spieler 2")
	await shot("41_anmelden")
	await tap(KEY_ENTER)
	expect(a.entrance != null and SeInput.party.is_empty(), "dasselbe Gerät zählt nicht als zweiter Spieler")
	await tap(KEY_ESCAPE)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await press(JOY_BUTTON_A)
	await ticks(25)
	expect(a.entrance == null and a.coop and a.seats.size() == 2, "Kampf zu zweit läuft")
	expect(a.seats[0].device == SeInput.KEYBOARD and a.seats[1].device == 0, "Tastatur links, Controller rechts")
	expect(root.disable_3d and a.split != null and a.seats[0].cam.lens().get_viewport() != a.seats[1].cam.lens().get_viewport(), "zwei Bildhälften")
	expect(a.enemies.size() == a.run.foes().size() and a.enemies.size() == 3, "Runde mit drei Gegnern")
	await ticks(60)
	await shot("42_runde1")
	var p := a.seats[0].fighter
	var q := a.seats[1].fighter
	far()
	key(KEY_W, true)
	await ticks(20)
	expect(p.motion.velocity.length() > 4.0 and q.motion.velocity.length() < 0.1, "W bewegt nur Spieler 1")
	key(KEY_W, false)
	await ticks(20)
	stick(JOY_AXIS_LEFT_Y, -1.0)
	await ticks(20)
	expect(q.motion.velocity.length() > 4.0 and p.motion.velocity.length() < 0.1, "Stick bewegt nur Spieler 2")
	stick(JOY_AXIS_LEFT_Y, 0.0)
	await ticks(20)
	var yaw := a.seats[0].cam.yaw
	var other := a.seats[1].cam.yaw
	stick(JOY_AXIS_RIGHT_X, 1.0)
	await ticks(20)
	stick(JOY_AXIS_RIGHT_X, 0.0)
	expect(a.seats[0].cam.yaw == yaw and a.seats[1].cam.yaw != other, "rechter Stick dreht nur Bild 2")
	other = a.seats[1].cam.yaw
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(80, 0)
	a._unhandled_input(m)
	expect(a.seats[1].cam.yaw == other and (a.seats[0].cam.yaw != yaw or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED), "Maus dreht nur Bild 1")
	far()
	pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await ticks(3)
	pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	expect(q.acting() and not p.acting(), "R1 schlägt nur mit Spieler 2")
	await tap(KEY_TAB)
	expect(a.seats[0].lock != null and a.seats[1].lock == null, "eigenes Ziel je Spieler")
	await tap(KEY_TAB)
	# Fallen und Aufhelfen
	far()
	q.take_hit({"damage": 999.0, "stagger": 0.0, "knock": 0.0}, Vector3.ZERO)
	p.position = q.position + Vector3(1.0, 0, 0.3)
	await ticks(50)
	far()
	expect(a.result == "" and not q.alive(), "Spieler 2 gefallen, Kampf geht weiter")
	key(KEY_E, true)
	await ticks(70)
	await shot("43_aufhelfen")
	expect(a.rescue.share(q) > 0.3, "Aufhelfen läuft")
	far()
	await ticks(75)
	key(KEY_E, false)
	expect(q.alive() and q.hp < q.max_hp, "Spieler 2 steht wieder")
	await ticks(20)
	await shot("44_wieder_auf")
	# Runde gewinnen, Gaben nacheinander
	for e in a.alive_enemies():
		e.take_hit({"damage": 999.0, "stagger": 0.0, "knock": 3.0}, p.position)
		a._enemy_down(e, "Test", false)
	for i in 900:
		if a.phase == SeArena.GIFT:
			break
		await physics_frame
	await ticks(40)
	expect(a.gifts.visible and a.chooser == 0, "Spieler 1 wählt zuerst")
	await shot("45_gabe1")
	await press(JOY_BUTTON_A)
	expect(a.run.taken.is_empty(), "Spieler 2 kann nicht für Spieler 1 wählen")
	for i in 2:
		if a.chooser == 0:
			await tap(KEY_ENTER)
			await ticks(40)
	expect(a.gifts.visible and a.chooser == 1, "dann Spieler 2")
	await shot("46_gabe2")
	var before := a.run.taken.size()
	await tap(KEY_ENTER)
	expect(a.run.taken.size() == before, "Spieler 1 kann nicht für Spieler 2 wählen")
	await press(JOY_BUTTON_DPAD_RIGHT)
	for i in 2:
		if a.phase == SeArena.GIFT:
			await press(JOY_BUTTON_A)
			await ticks(40)
	expect(a.phase == SeArena.FIGHT and a.run.index == 1, "Runde 2 beginnt")
	await ticks(120)
	await shot("47_runde2")
	# Pause durch beide, Controller weg
	await press(JOY_BUTTON_START)
	expect(paused and a.pause_menu.visible, "Options pausiert")
	await tap(KEY_ESCAPE)
	expect(not paused, "Esc setzt fort")
	a._joy_changed(0, false)
	expect(paused and a.pause_menu.visible, "abgezogener Controller pausiert")
	a._joy_changed(2, true)
	expect(a.seats[1].device == 2 and SeInput.party[1] == 2, "wieder angesteckt: übernimmt den Platz")
	a._joy_changed(0, true)
	expect(a.seats[1].device == 0 or Input.get_connected_joypads().has(2), "alte Nummer geht auch")
	a.pause_menu.close()
	# Neustart behält zwei Spieler, der Titel nicht
	a.pause_menu._restart()
	await scene_changed
	a = current_scene as SeArena
	await ticks(10)
	expect(a.coop and a.seats.size() == 2 and a.entrance == null, "Neustart wieder zu zweit")
	for f in a.players():
		f.take_hit({"damage": 999.0, "stagger": 0.0, "knock": 0.0}, Vector3.ZERO)
	await ticks(100)
	expect(a.result == "lost" and a.hud._end.visible, "beide gefallen: Niederlage")
	await shot("48_ende")
	a.pause_menu._to_title()
	await scene_changed
	a = current_scene as SeArena
	await ticks(10)
	expect(not a.coop and a.entrance != null and not root.disable_3d, "zurück am Titel, ein Bild")
	print(checks, " Tests, ", failed, " Fehler")
	quit(1 if failed > 0 else 0)
