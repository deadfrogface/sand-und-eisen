class_name SeWorld
extends Node3D
## Die Arena als Greybox: Sandboden, Mauerring mit Säulen, drei Ränge mit Publikum (MultiMesh, hüpft nach Stimmung),
## Sonnensegel, warmes Abendlicht. Keine Physik – die Arena hält Kämpfer selbst im Kreis.

const RINGS := [[16.0, 2.6, 110], [18.0, 4.0, 130], [20.0, 5.4, 150]]

var _crowd: MultiMeshInstance3D
var _base: Array[Transform3D] = []
var _phase: Array[float] = []


func build() -> void:
	var r := float(SeConfig.rules()["arenaRadius"])
	_light()
	_disc(r + 1.0, 0.2, Color("d8b27a"), -0.1)
	_disc(r * 0.35, 0.03, Color("c9a06a"), 0.0)
	var stone := Color("8a7a66")
	for i in 40:
		var a := TAU * i / 40.0
		var seg := _box(Vector3(2.3, 2.4, 0.6), stone)
		seg.position = Vector3(sin(a), 0, cos(a)) * (r + 0.8) + Vector3(0, 1.2, 0)
		seg.rotation.y = a
		if i % 5 == 0:
			var col := _box(Vector3(0.7, 3.6, 0.7), Color("a39178"))
			col.position = Vector3(sin(a), 0, cos(a)) * (r + 0.9) + Vector3(0, 1.8, 0)
	for ring: Array in RINGS:
		for i in 48:
			var a := TAU * i / 48.0
			var step := _box(Vector3(2.8, float(ring[1]), 2.2), stone.darkened(0.1 + 0.05 * RINGS.find(ring)))
			step.position = Vector3(sin(a), 0, cos(a)) * float(ring[0]) + Vector3(0, float(ring[1]) * 0.5, 0)
			step.rotation.y = a
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var cloth := _box(Vector3(5.0, 0.08, 3.5), Color("8e2a22") if i % 2 == 0 else Color("d9c9a3"))
		cloth.position = Vector3(sin(a), 0, cos(a)) * 21.0 + Vector3(0, 8.5, 0)
		cloth.rotation = Vector3(0.35, a, 0)
	_people()


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("ffd9a8")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("6b4a3a")
	sm.sky_horizon_color = Color("e8a86a")
	sm.ground_horizon_color = Color("b98a5a")
	sm.ground_bottom_color = Color("3a2a20")
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color("d8a873")
	e.fog_density = 0.006
	env.environment = e
	add_child(env)


func _disc(radius: float, h: float, c: Color, y: float) -> void:
	var m := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = radius
	cy.bottom_radius = radius
	cy.height = h
	cy.radial_segments = 64
	m.mesh = cy
	m.position.y = y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 1.0
	m.material_override = mat
	add_child(m)


func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.95
	m.material_override = mat
	add_child(m)
	return m


func _people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cap := CapsuleMesh.new()
	cap.radius = 0.22
	cap.height = 0.9
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	cap.material = mat
	mm.mesh = cap
	var n := 0
	for ring: Array in RINGS:
		n += int(ring[2])
	mm.instance_count = n
	var palette: Array[Color] = [Color("8e2a22"), Color("d9c9a3"), Color("6b5a3a"), Color("b07a3a"), Color("4f4236"), Color("c98f63")]
	var i := 0
	for ring: Array in RINGS:
		for k in int(ring[2]):
			var a := TAU * (k + rng.randf() * 0.5) / float(ring[2])
			var p := Vector3(sin(a), 0, cos(a)) * (float(ring[0]) + rng.randf_range(-0.6, 0.6)) + Vector3(0, float(ring[1]) + 0.45, 0)
			var t := Transform3D(Basis(Vector3.UP, a), p)
			mm.set_instance_transform(i, t)
			mm.set_instance_color(i, palette[rng.randi() % palette.size()])
			_base.append(t)
			_phase.append(rng.randf() * TAU)
			i += 1
	_crowd = MultiMeshInstance3D.new()
	_crowd.multimesh = mm
	add_child(_crowd)


## Publikum hüpft je nach Stimmung (0..3).
func animate(mood: int, t: float) -> void:
	if _crowd == null:
		return
	var amp := [0.02, 0.08, 0.18, 0.32][mood] as float
	var spd := 4.0 + mood * 2.5
	for i in _base.size():
		var xf := _base[i]
		xf.origin.y += absf(sin(t * spd + _phase[i])) * amp
		_crowd.multimesh.set_instance_transform(i, xf)
