extends SceneTree
## Bildfolge der Schläge (Kombo 1–3, schwer, Sprungangriff, Treffer) als ein Bild je Schlag: tools/.out/40_….png
## godot --path . --resolution 480x480 -s res://tools/strike_strip.gd

const OUT := "res://tools/.out/"
const DT := 1.0 / 60.0
const N := 8


func _initialize() -> void:
	call_deferred("_go")


func _go() -> void:
	var a := SeArena.new()
	a.duel = true
	a.autoplay = true
	a.seed_value = 4
	root.add_child(a)
	a.set_physics_process(false)
	a.set_process(false)
	a.hud.hide()
	var p := a.player
	var e := a.enemies[0]
	for x in a.enemies:
		x.position = Vector3(9, 0, 9)
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.make_current()
	for s: Array in [["40_kombo1", p, SeCombat.LIGHT, 0], ["41_kombo2", p, SeCombat.LIGHT, 1], ["42_kombo3", p, SeCombat.LIGHT, 2], ["43_schwer", p, SeCombat.HEAVY, 0], ["44_gegner", e, SeCombat.LIGHT, 0], ["45_sprung", e, SeCombat.HEAVY, 0]]:
		var f: SeFighter = s[1]
		f.leaps = s[0] == "45_sprung"
		f.position = Vector3.ZERO
		f.facing = Vector3.FORWARD
		f._enter(SeFighter.IDLE, 0.0)
		for i in 40:
			f.step(DT)
		f.combo = int(s[3]) - 1
		if int(s[3]) > 0:  # aus der Erholung des vorigen Schlags
			f.attack_kind = SeCombat.LIGHT
			f._enter(SeFighter.RECOVER, 0.4)
			f.state_t = 0.2
			f.step(DT)
		f.try_attack(String(s[2]))
		var total := 0.0
		for t: float in f.timings(String(s[2])):
			total += t
		var strip := Image.create(300 * N, 400, false, Image.FORMAT_RGB8)
		var steps := maxi(1, int(total / DT / N))
		for i in N:
			for k in steps:
				f.step(DT)
				a.view.fx.update_trails(DT, a.fighters())
			cam.look_at_from_position(f.position + Vector3(3.6, 1.5, -1.6), f.position + Vector3(0, 0.95, -0.3))
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			strip.blit_rect(img, Rect2i((img.get_width() - 300) / 2, (img.get_height() - 400) / 2, 300, 400), Vector2i(300 * i, 0))
		strip.resize(150 * N, 200)
		strip.save_png(OUT + String(s[0]) + ".png")
		f.position = Vector3(9, 0, -9)
	print("STRIPS: ok")
	quit()
