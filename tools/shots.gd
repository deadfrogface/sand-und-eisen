extends Node
## Prüfbilder: Arena im Selbstspiel, Bilder nach einigen Sekunden nach tools/.out/.
## godot --path . --resolution 1280x720 res://tools/shots.tscn

const OUT := "res://tools/.out/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var a := SeArena.new()
	a.autoplay = true
	a.seed_value = 3
	add_child(a)
	for t: Array in [[1.5, "01_start"], [2.0, "02_geschenk"], [5.0, "03_kampf"], [9.0, "04_kampf"], [16.0, "05_spaeter"]]:
		await get_tree().create_timer(maxf(0.05, float(t[0]) - a.time), true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + String(t[1]) + ".png")
		if t[1] == "01_start":
			a.crowd.favor = 100.0
	# Übersicht und Tor mit freier Kamera
	for v: Array in [["06_uebersicht", Vector3(0, 9, 12), Vector3(0, 4, -20)], ["07_tor", Vector3(-6, 1.8, 3), Vector3(-14, 2.2, 0)],
			["08_raenge", Vector3(4, 1.4, 4), Vector3(14, 9, 14)]]:
		var cam := Camera3D.new()
		cam.fov = 62.0
		add_child(cam)
		cam.look_at_from_position(v[1], v[2])
		cam.make_current()
		await get_tree().create_timer(0.3, true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + String(v[0]) + ".png")
		cam.queue_free()
	print("SHOTS: ok, Ergebnis=%s, Zeit=%.1f" % [a.result, a.time])
	get_tree().quit()
