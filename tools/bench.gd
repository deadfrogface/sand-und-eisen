extends Node
## Leistung messen: Arena im Selbstspiel, 2 s Anlauf, 6 s Messung, ohne VSync.
## godot --path . --resolution 1920x1080 res://tools/bench.tscn -- --off=vfog,ssil,ssao,msaa,shadow,crowd,glow,post --scale=0.75
## --coop misst das geteilte Bild zu zweit.
## --cpu misst ohne Zeichnen (nur Spiel-Logik, Animation, Skripte).
## Ausgabe: BENCH <Schalter> fps=<Mittel> p95=<ms>

var _times: Array[float] = []
var _measure := false


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var off: Array[String] = []
	var scale := 1.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--off="):
			for s: String in a.trim_prefix("--off=").split(","):
				off.append(s)
		if a.begins_with("--scale="):
			scale = float(a.trim_prefix("--scale="))
	if "--norig" in OS.get_cmdline_user_args():
		SeRig._checked = true
		SeRig._scene = null
	var a: Node3D
	if "--empty" in OS.get_cmdline_user_args():
		a = Node3D.new()
		add_child(a)
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(40, 40)
		mi.mesh = pm
		a.add_child(mi)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, 30, 0)
		a.add_child(sun)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		a.add_child(we)
		var cam := Camera3D.new()
		a.add_child(cam)
		cam.look_at_from_position(Vector3(0, 6, 11), Vector3(0, 1, 0))
		cam.make_current()
	elif "--world" in OS.get_cmdline_user_args():
		a = Node3D.new()
		add_child(a)
		var w := SeWorld.new()
		a.add_child(w)
		w.build()
		var cam := Camera3D.new()
		a.add_child(cam)
		cam.look_at_from_position(Vector3(0, 6, 11), Vector3(0, 1, 0))
		cam.make_current()
	else:
		var ar := SeArena.new()
		ar.duel = true
		if "--coop" in OS.get_cmdline_user_args():  # geteiltes Bild, vollste Runde (5 Gegner)
			ar.duel = false
			ar.coop = true
			ar.run.index = 3
		ar.autoplay = true
		ar.seed_value = 3
		add_child(ar)
		a = ar
	await get_tree().process_frame
	var vp := get_viewport()
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--q="):
			for w: Node in a.find_children("*", "", true, false):
				if w is SeWorld:
					(w as SeWorld).set_quality(int(q.trim_prefix("--q=")))
	if scale < 1.0:
		vp.scaling_3d_scale = scale
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if SeQuality.current == 2 else Viewport.SCALING_3D_MODE_BILINEAR
	if "msaa" in off:
		vp.msaa_3d = Viewport.MSAA_DISABLED
	var env := (a.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	if "vfog" in off:
		env.volumetric_fog_enabled = false
	if "ssil" in off:
		env.ssil_enabled = false
	if "ssao" in off:
		env.ssao_enabled = false
	if "glow" in off:
		env.glow_enabled = false
	for n: Node in a.find_children("*", "DirectionalLight3D", true, false):
		var l := n as DirectionalLight3D
		if "shadow" in off:
			l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if "crowd" in off:
		for n: Node in a.find_children("*", "MultiMeshInstance3D", true, false):
			(n as Node3D).visible = false
	if "post" in off:
		for n: Node in a.find_children("*", "ColorRect", true, false):
			(n as CanvasItem).visible = false
	if "omni" in off:
		for n: Node in a.find_children("*", "OmniLight3D", true, false):
			(n as Light3D).shadow_enabled = false
			(n as Node3D).visible = false
	await get_tree().create_timer(2.0).timeout
	if "--scan" in OS.get_cmdline_user_args():
		await _scan(a)
		get_tree().quit()
		return
	if "--cpu" in OS.get_cmdline_user_args():
		# nur Rechenzeit: Bild wird nicht gezeichnet
		RenderingServer.render_loop_enabled = false
	_measure = true
	await get_tree().create_timer(6.0).timeout
	_measure = false
	_times.sort()
	var sum := 0.0
	for t in _times:
		sum += t
	var avg := sum / maxf(1.0, _times.size())
	var p95 := _times[int(_times.size() * 0.95)] if _times.size() > 0 else 0.0
	print("BENCH off=%s scale=%.2f fps=%.1f p95=%.1fms frames=%d" % [",".join(off) + " q=%d" % SeQuality.level(), get_viewport().scaling_3d_scale, 1.0 / maxf(avg, 0.0001), p95 * 1000.0, _times.size()])
	var slow := 0
	for t in _times:
		if t > 1.0 / 50.0:
			slow += 1
	print("BENCH verteilung p50=%.1fms p99=%.1fms max=%.1fms über20ms=%d" % [_times[_times.size() / 2] * 1000.0,
		_times[int(_times.size() * 0.99)] * 1000.0, _times[-1] * 1000.0, slow])
	print("BENCH langsam ", " ".join(_slow))

	print("BENCH monitor process=%.1fms physics=%.1fms draws=%d prims=%d objects=%d nodes=%d" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	get_tree().quit()


var _slow: Array = []


var _last_us := 0


func _process(_delta: float) -> void:
	# echte Uhrzeit statt delta: delta ist bei Trefferstopp (time_scale) verkleinert
	var now := Time.get_ticks_usec()
	var delta := (now - _last_us) / 1000000.0
	_last_us = now
	if _measure and delta < 1.0:
		_times.append(delta)
		if delta > 0.02 and _slow.size() < 12:
			_slow.append("%.0fms(phys %.0f proc %.0f)" % [delta * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])


func _fps(sec: float) -> float:
	_times.clear()
	_measure = true
	await get_tree().create_timer(sec).timeout
	_measure = false
	var sum := 0.0
	for t in _times:
		sum += t
	return _times.size() / maxf(sum, 0.0001)


## Jede Materialgruppe einzeln ausblenden und messen, wie viel schneller es wird.
func _scan(root: Node) -> void:
	var groups: Dictionary = {}
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var key := n.get_class()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var m: Material = mi.material_override
			if m == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				m = mi.get_active_material(0)
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				key = (m as ShaderMaterial).shader.resource_path.get_file()
			elif m != null:
				key = m.get_class()
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(n)
	var base := await _fps(2.0)
	print("SCAN alles %.1f fps" % base)
	for key: String in groups:
		for n: Node3D in groups[key]:
			n.visible = false
		var f := await _fps(2.0)
		print("SCAN ohne %-22s (%3d Stück) %.1f fps" % [key, (groups[key] as Array).size(), f])
		for n: Node3D in groups[key]:
			n.visible = true
