extends Node
## Prüfbilder: Arena im Selbstspiel, Bilder nach einigen Sekunden nach tools/.out/.
## godot --path . --resolution 1280x720 res://tools/shots.tscn

const OUT := "res://tools/.out/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Für die Bilder öfter abtrennen, damit Stümpfe und Glieder im Sand zu sehen sind (Spielwerte bleiben in config/)
	SeGore.cfg()["chance"]["sword"] = {"light": 0.6, "heavy": 1.0}
	SeConfig.rules()["enemy"]["weapons"] = ["club", "club", "club"]
	SeConfig.rules()["player"]["hp"] = 400
	var a := SeArena.new()
	a.duel = true
	a.autoplay = true
	a.seed_value = 3
	add_child(a)
	for t: Array in [[1.5, "01_start"], [2.0, "02_geschenk"], [5.0, "03_kampf"], [7.0, "03b_kampf"], [9.0, "04_kampf"], [12.0, "04b_kampf"], [16.0, "05_spaeter"]]:
		await get_tree().create_timer(maxf(0.05, float(t[0]) - a.time), true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + String(t[1]) + ".png")
		if t[1] == "01_start":
			a.crowd.favor = 100.0
	# Nahaufnahme: abgetrenntes Glied und ein Gefallener
	var limb := Vector3.INF
	for p: Dictionary in a.pickups:
		if (p["weapon"] as SeWeapon).id == "limb":
			limb = p["pos"]
	if limb != Vector3.INF:
		var c := Camera3D.new()
		c.fov = 50.0
		add_child(c)
		c.look_at_from_position(limb + Vector3(1.6, 1.4, 1.6), limb + Vector3(0, 0.2, 0))
		c.make_current()
		await get_tree().create_timer(0.3, true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + "09_glied.png")
		c.queue_free()
	# Übersicht und Tor mit freier Kamera
	for v: Array in [["06_uebersicht", Vector3(0, 9, 12), Vector3(0, 4, -20)], ["07_tor", Vector3(-6, 1.8, 3), Vector3(-14, 2.2, 0)],
			["08_raenge", Vector3(4, 1.4, 4), Vector3(14, 9, 14)]]:
		if a.hud != null:
			a.hud.visible = false  # freie Kamera: Bild ohne Anzeige
		var cam := Camera3D.new()
		cam.fov = 62.0
		add_child(cam)
		cam.look_at_from_position(v[1], v[2])
		cam.make_current()
		await get_tree().create_timer(0.3, true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + String(v[0]) + ".png")
		cam.queue_free()
	# Kamera am Rand: Kämpfer an der Wand, Kamera schaut von der Wand her – darf nicht durch Wand/Publikum fahren
	if a.cam != null:
		a.hud.visible = true
		a.cam.make_current_cam()
		a.player.position = Vector3(0, 0, 12.4)
		a.cam.position = a.player.position
		a.cam.lock = null
		a.cam.yaw = 0.0
		a.cam.pitch = -0.2
		for i in 20:
			a.player.position = Vector3(0, 0, 12.4)
			a.cam.position = a.player.position
			a.cam.yaw = 0.0
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + "17_rand.png")
	# Pausenmenü und Steuerungsübersicht
	if a.hud != null and a.pause_menu != null:
		a.hud.visible = true
		a.pause_menu.open()
		await get_tree().create_timer(0.3, true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + "15_pause.png")
		a.pause_menu._toggle_controls()
		await get_tree().create_timer(0.2, true, false, true).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OUT + "16_steuerung.png")
		a.pause_menu._toggle_controls()
		a.pause_menu.close()
	var first := a.result
	a.queue_free()
	await get_tree().process_frame
	await _staged()
	print("SHOTS: ok, Ergebnis=%s" % first)
	get_tree().quit()


## Gestellte Nahaufnahmen: Brüche, eingeschlagener Schädel, Wurf in die Ränge.
func _staged() -> void:
	var b := SeArena.new()
	b.duel = true
	b.seed_value = 7
	add_child(b)
	await get_tree().create_timer(0.4, true, false, true).timeout
	var p := b.player
	p.position = Vector3.ZERO
	p.facing = Vector3(0, 0, 1)
	var es := b.alive_enemies()
	es[0].position = Vector3(1.4, 0, 2.4)
	es[1].position = Vector3(-1.4, 0, 2.6)
	es[2].position = Vector3(0, 0, -7)
	for e in es:
		e.stagger(6.0)
	b.hits.fracture(p, es[0], "armR")
	b.hits.fracture(p, es[0], "legL")
	es[1].helmet = 0.0
	es[1].body.break_helmet()
	b.hits.crush(p, es[1])
	es[0].stagger(6.0)
	es[2].stagger(6.0)
	var c := Camera3D.new()
	c.fov = 45.0
	add_child(c)
	c.look_at_from_position(Vector3(-3.6, 1.5, 4.6), Vector3(0.2, 0.7, 2.4))
	c.make_current()
	await get_tree().create_timer(0.9, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "10_wucht.png")
	# Kopf in die Ränge
	p.equip(SeWeapon.new("head"))
	p.facing = Vector3(1, 0, 0.4).normalized()
	c.look_at_from_position(Vector3(-2.5, 2.0, -2.0), Vector3(8, 4.5, 3.5))
	b.throw_item(p, null, true)
	await get_tree().create_timer(0.45, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "11_wurf.png")
	await get_tree().create_timer(1.0, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "12_menge.png")
	print("STAGED: crowdThrows=%d Gunst=%.0f" % [int(b.stats.get("crowdThrows", 0)), b.crowd.favor])
	b.queue_free()
	await get_tree().process_frame
	await _grab()


## Gestellt: Griff und Finisher.
func _grab() -> void:
	var g := SeArena.new()
	g.duel = true
	g.seed_value = 11
	add_child(g)
	await get_tree().create_timer(0.4, true, false, true).timeout
	var p := g.player
	p.position = Vector3.ZERO
	p.facing = Vector3(0, 0, 1)
	var es := g.alive_enemies()
	es[0].position = Vector3(0, 0, 1.0)
	es[0].hp = es[0].max_hp * 0.3
	for i in es.size():
		if i > 0:
			es[i].position = Vector3(6.0 * i - 9.0, 0, -8)
		es[i].stagger(6.0)
	g.seats[0].grab()
	var c := Camera3D.new()
	c.fov = 45.0
	add_child(c)
	c.look_at_from_position(Vector3(3.2, 1.6, 1.4), Vector3(0, 0.9, 0.6))
	c.make_current()
	await get_tree().create_timer(0.3, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "13_griff.png")
	var kind := g.grabs.finish(p)
	await get_tree().create_timer(0.5, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT + "14_finisher.png")
	print("GRAB: %s, Waffe %s, Gegner tot=%s" % [kind, p.weapon.id, not es[0].alive()])
