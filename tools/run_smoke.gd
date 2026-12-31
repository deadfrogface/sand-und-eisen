extends SceneTree
## Ganzer Durchlauf in der echten Spielszene mit Tastendrücken: Runden, Gabenmenü, Pause darin, Endbild. Mit Fenster
## entstehen Bilder in tools/.out/ (30_…). godot --fixed-fps 60 -s res://tools/run_smoke.gd
## Speichert einen Bestwert: eigenes Benutzerverzeichnis (APPDATA) verwenden.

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


func key(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await ticks(2)


func ticks(n: int) -> void:
	for i in n:
		await process_frame


func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + id + ".png")


func until(cond: Callable, most: int = 1500) -> bool:
	for i in most:
		if cond.call():
			return true
		await process_frame
	return false


func _test() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	SeEntrance.seen = true
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	a = current_scene as SeArena
	await ticks(30)
	await shot("30_runde1")
	for r in a.run.count():
		expect(a.run.index == r and a.phase == SeArena.FIGHT, "Runde %d läuft" % (r + 1))
		a.player.hp = a.player.max_hp
		await ticks(70)
		await shot("31_runde%d" % (r + 1))
		for e in a.alive_enemies():
			e.take_hit({"damage": 999.0, "stagger": 0.0, "knock": 3.0}, a.player.position)
			a._enemy_down(e, "Test", false)
		await ticks(3)
		expect(Engine.time_scale < 1.0, "Zeitlupe nach dem letzten Gegner")
		if r == a.run.count() - 1:
			break
		await ticks(75)
		await shot("32_sieg%d" % (r + 1))
		expect(await until(func() -> bool: return a.phase == SeArena.GIFT), "Gaben werden angeboten")
		expect(a.gifts.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Menü offen, Maus frei")
		expect(Engine.time_scale == 1.0, "Zeitlupe vorbei")
		await key(KEY_ENTER)
		expect(a.gifts.visible, "sofortiger Tastendruck wählt nichts")
		await ticks(40)
		await shot("33_gaben%d" % (r + 1))
		if r == 0:
			await key(KEY_ESCAPE)
			expect(paused and a.pause_menu.visible, "Pause im Gabenmenü")
			await key(KEY_ESCAPE)
			expect(not paused and a.gifts.visible, "zurück zur Auswahl")
		await key(KEY_RIGHT)
		for pick in 2:
			if a.phase == SeArena.GIFT:
				await key(KEY_ENTER)
				await ticks(40)
		expect(a.run.taken.size() > r and a.phase == SeArena.FIGHT, "Gabe gewählt, Runde beginnt")
	await ticks(150)
	expect(a.result == "won" and a.hud._end.visible, "Endbild nach dem Champion")
	expect(a.new_best and SeRun.best() == a.run.fame, "Bestwert gespeichert")
	await shot("34_ende")
	print(checks, " Tests, ", failed, " Fehler")
	quit(1 if failed > 0 else 0)
