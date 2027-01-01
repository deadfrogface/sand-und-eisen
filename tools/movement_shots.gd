extends SceneTree
## Feste Prüfbilder ohne Abhängigkeit von der Bildrate.
## godot --language de --resolution 1280x720 -s res://tools/movement_shots.gd

const OUT := "res://tools/.out/"
const DT := 1.0 / 60.0
var arena: SeArena


func _initialize() -> void:
	call_deferred("_capture")


func _shot(id: String) -> void:
	arena.view.update(DT)
	await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(OUT + id + ".png")
	print(id, " ", error_string(err))
	if err != OK:
		quit(1)


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	arena = SeArena.new()
	arena.duel = true
	arena.autoplay = true
	arena.seed_value = 81
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.cam.set_process(false)
	var p := arena.player
	var target := arena.enemies[1]
	for i in 54:
		arena.step(DT)
		arena.cam._process(DT)
	arena.autoplay = false
	await _shot("18_lauf")
	p.position = Vector3(0, 0, 2)
	arena.enemies[0].position = Vector3(-3.2, 0, -0.5)
	target.position = Vector3.ZERO
	arena.enemies[2].position = Vector3(3.35, 0, 0.7)
	arena.seats[0].lock = target
	arena.seats[0].keep_lock()
	arena.time = 14.0
	arena.crowd.favor = 48.0
	arena.cam.dist = 5.2
	arena.cam.pitch = -0.43
	for f in arena.fighters():
		f.set_move(Vector3.ZERO)
		f.face_target = (p.position - f.position) if f != p else (target.position - p.position)
	for i in 70:
		for f in arena.fighters():
			f.step(DT)
		arena.cam._process(DT)
	p.set_block(true)
	target.try_attack(SeCombat.HEAVY)
	for i in 22:
		p.step(DT)
		target.step(DT)
	await _shot("19_deckung")
	p.try_attack(SeCombat.BASH)
	for i in 10:
		p.step(DT)
	await _shot("20_schildstoss")
	for i in 45:
		p.step(DT)
		target.step(DT)
	p.set_move(Vector3.RIGHT)
	p.try_jump()
	for i in 16:
		p.step(DT)
	await _shot("21_sprung")
	for i in 32:
		p.step(DT)
	await _shot("21b_landung")
	p.position = Vector3(0, 0, float(SeConfig.rules()["arenaRadius"]) - 0.5)
	p.set_move(Vector3.ZERO)
	target.position = p.position + Vector3.FORWARD * 2.0
	arena.cam.dist = 6.5
	for i in 80:
		p.step(DT)
		target.step(DT)
		arena.cam._process(DT)
	await _shot("21c_wand")
	arena.pause_menu.open()
	arena.pause_menu._toggle_controls()
	await _shot("22_belegung")
	arena.pause_menu.close()
	arena.result = "won"
	arena.end_time = 1.5
	arena.kills = arena.enemies.size()
	await _shot("23_ende")
	arena.queue_free()
	for i in 4:
		await process_frame
	quit()
