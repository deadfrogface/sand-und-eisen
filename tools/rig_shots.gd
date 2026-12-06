extends Node3D
## Prüfbilder der Mixamo-Figur: jeder Zustand einmal, Bilder nach tools/.out/rig_*.png.
## godot --path . --resolution 960x720 res://tools/rig_shots.tscn

const OUT := "res://tools/.out/"
const STATES := [["idle", "", 0.5, 0.0], ["walk", "", 0.5, 1.4], ["run", "", 0.5, 4.5], ["windup", "light", 0.2, 0.0], ["active", "light", 0.5, 0.0],
	["windup", "heavy", 0.1, 0.0], ["active", "heavy", 0.5, 0.0], ["block", "", 0.5, 0.0], ["stagger", "", 0.5, 0.0], ["dead", "", 0.5, 0.0], ["held", "", 0.5, 0.0]]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("caa27a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("6a5560")
	add_child(env)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(10, 10)
	floor.mesh = pm
	floor.material_override = SeLook.mat(SeLook.SAND, 0.0, 0.0)
	add_child(floor)
	if not SeRig.available():
		print("RIG: fehlt")
		get_tree().quit(1)
		return
	var b := SeRig.new()
	add_child(b)
	b.build("galea", SeLook.BLOOD_RED, SeLook.SKIN)
	b.set_weapon("sword")
	b.set_shield(true)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	for view: Array in [["v", Vector3(2.2, 1.5, -3.2)], ["s", Vector3(3.6, 1.3, 0.2)]]:
		cam.look_at_from_position(view[1], Vector3(0, 0.95, 0))
		for i in STATES.size():
			var st: Array = STATES[i]
			for f in 12:
				b.animate(1.0 / 30.0, {"state": st[0], "kind": st[1], "k": 1.0 - float(st[2]), "speed": st[3], "side": 0.0, "t": f / 30.0})
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OUT + "rig_%s_%02d_%s%s.png" % [view[0], i, st[0], st[1]])
	print("RIG: ok")
	get_tree().quit()


