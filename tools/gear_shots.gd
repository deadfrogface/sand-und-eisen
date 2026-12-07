extends Node3D
## Prüfbilder der Ausrüstungs-Modelle (assets/gear): jedes Teil von vorn (−Z) und von der Seite, Ursprung als Kreuz.
## godot --path . --resolution 960x720 res://tools/gear_shots.tscn

const OUT := "res://tools/.out/"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("6a5a4a")
	env.environment.ambient_light_color = Color("9a8a7a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	add_child(env)
	var cross := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.02, 0.02)
	cross.mesh = bm
	add_child(cross)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.make_current()
	var names: Array = ["helmet", "shield", "sword", "club"]
	if not OS.get_cmdline_user_args().is_empty():
		names = Array(OS.get_cmdline_user_args())
	for name: String in names:
		var n := SeGear.model(name)
		if n == null:
			continue
		add_child(n)
		# große Requisiten (Statue, Ständer) aus mehr Abstand, Blick auf die Mitte
		var big := name in ["statue", "rack"]
		var d := 5.5 if big else 2.2
		var mid := Vector3(0, 0.9 if big else 0.0, 0)
		for v: Array in [["vorn", Vector3(0, 0.1, -d)], ["seite", Vector3(d, 0.1, 0)], ["oben", Vector3(0, d, 0.01)]]:
			cam.look_at_from_position(mid + (v[1] as Vector3), mid)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OUT + "gear_%s_%s.png" % [name, v[0]])
		n.queue_free()
	print("GEAR: ok")
	get_tree().quit()
