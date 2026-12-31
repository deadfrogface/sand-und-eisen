class_name SeFx
extends Node3D
## Effekte im Tusche-Stil: Blut als Tuschespritzer (Partikel + Flecken im Sand), Funken bei Metall und Paraden,
## Sandstaub bei Ausweichen, Sturz und Bruch, Splitter bei zerbrochenen Waffen, Schwungspuren der Waffen.
## Nur sichtbar (Arena ruft das nur mit visual = true auf); hat keinen Einfluss auf den Kampf.

const MAX_SPLATS := 36
const GROUND_LAYER := 2  # Sichtebene nur für den Sand: Flecken liegen nie auf Figuren
const TRAIL_TIME := 0.16

static var _splat_tex: Array[ImageTexture] = []
var _splats: Array[Decal] = []
var _trails: Dictionary = {}  # Kämpfer -> Array von [tip, base, zeit]
var _petals: GPUParticles3D
var _trail_mesh: ImmediateMesh
var _t := 0.0
var _mats: Dictionary = {}
var _pool: Dictionary = {}  # Schlüssel der Einstellungen -> freie Emitter
var _kinds: Dictionary = {}  # Schlüssel -> [Prozess-Material, Mesh]
var _fade: GradientTexture1D


func _ready() -> void:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	_fade = GradientTexture1D.new()
	_fade.gradient = ramp
	_trail_mesh = ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _trail_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)
	if _splat_tex.is_empty():
		for i in 4:
			_splat_tex.append(_make_splat(i))


## Einmal jeden Effekt unsichtbar unter dem Boden abspielen: legt die Emitter im Pool an und lässt die Grafikkarte
## die Shader vorab übersetzen – sonst ruckelt der erste Treffer (gemessen 40 ms).
func prewarm() -> void:
	var at := Vector3(0, -40, 0)
	for s: float in [0.0, 0.5, 1.0]:
		blood(at, Vector3.FORWARD, s)
	sparks(at, Vector3.UP, true)
	sparks(at, Vector3.UP, false)
	splinters(at, Vector3.UP)
	shatter(at, true)
	shatter(at, false)
	bone(at)
	dust(at, 0.3)
	dust(at, 1.0)
	for d: Decal in _splats:
		d.queue_free()
	_splats.clear()


# --- Ausbrüche ------------------------------------------------------------------------

## Treffer mit Schaden: Tuschespritzer in Schlagrichtung, Fleck im Sand.
func blood(at: Vector3, dir: Vector3, strength: float) -> void:
	var n := int(lerpf(12.0, 32.0, clampf(strength, 0.0, 1.0)))
	# schnelle feine Strähnen, langsame Tropfen, dazu ein Hauch Nebel an der Wunde
	_burst(at, dir, n, 0.5, Vector2(3.0, 7.5), 24.0, Vector3(0, -9.8, 0), _mat("drop", Color("6a0f0b")), Vector2(0.022, 0.15), 0.0)
	_burst(at, dir, n / 2, 0.6, Vector2(1.0, 3.5), 55.0, Vector3(0, -9.8, 0), _mat("drop", Color("8e1a12")), Vector2(0.035, 0.07), 0.0)
	_burst(at, dir, 4, 0.28, Vector2(0.4, 1.2), 40.0, Vector3.ZERO, _mat("dust", Color(0.42, 0.05, 0.04, 0.4)), Vector2(0.12, 0.26), 0.6)
	splat(Vector3(at.x, 0.0, at.z) + Vector3(dir.x, 0, dir.z).normalized() * 0.8, lerpf(0.6, 1.3, strength))


## Körperteil ab: großer Spritzer, dazu pulsiert es eine Weile aus dem Stumpf (folgt dem Kämpfer).
func sever(at: Vector3, dir: Vector3, who: Node3D) -> void:
	blood(at, dir + Vector3(0, 0.6, 0), 1.0)
	blood(at, -dir + Vector3(0, 0.8, 0), 0.7)
	splat(Vector3(at.x, 0, at.z), 1.8)
	var off := at - who.position
	for i in 5:
		get_tree().create_timer(0.18 + i * 0.22, false).timeout.connect(_pulse.bind(who, off, dir, i))


func _pulse(who: Node3D, off: Vector3, dir: Vector3, i: int) -> void:
	if is_instance_valid(who):
		var p := who.position + off
		_burst(p, dir.rotated(Vector3.UP, randf_range(-0.5, 0.5)) + Vector3(0, 0.9, 0), 10, 0.5, Vector2(1.5, 3.0), 18.0, Vector3(0, -9.8, 0),
			_mat("drop", Color("6e120c")), Vector2(0.03, 0.13), 0.0)
		if i % 2 == 0:
			splat(Vector3(p.x, 0, p.z) + dir * 0.6, 0.6)


## Knochen bricht: weiße Splitter und ein kleiner Spritzer.
func bone(at: Vector3) -> void:
	_burst(at, Vector3.UP, 10, 0.5, Vector2(1.5, 3.5), 70.0, Vector3(0, -9.8, 0), _mat("chip", Color("d9cbb0")), Vector2(0.018, 0.05), 0.0)
	blood(at, Vector3.UP, 0.3)


## Kopf zertrümmert: großer Spritzer nach allen Seiten, Fleck.
func crush(at: Vector3, dir: Vector3) -> void:
	blood(at, dir + Vector3(0, 0.4, 0), 1.0)
	blood(at, Vector3.UP, 1.0)
	_burst(at, Vector3.UP, 14, 0.6, Vector2(2.0, 4.5), 120.0, Vector3(0, -9.8, 0), _mat("chip", Color("d9cbb0")), Vector2(0.018, 0.045), 0.0)
	splat(Vector3(at.x, 0, at.z) + dir * 0.5, 2.0)


## Metall auf Metall, Parade oder Block: Funken.
func sparks(at: Vector3, dir: Vector3, strong: bool) -> void:
	_burst(at, dir, 22 if strong else 12, 0.32, Vector2(4.0, 9.0), 70.0, Vector3(0, -12, 0), _mat("spark", Color("ffd98a")), Vector2(0.014, 0.16), 0.0)


## Holz auf Holz oder Schild: Splitter, kein Funkeln.
func splinters(at: Vector3, dir: Vector3) -> void:
	_burst(at, dir, 12, 0.6, Vector2(2.0, 5.0), 60.0, Vector3(0, -9.8, 0), _mat("chip", SeLook.WOOD.darkened(0.2)), Vector2(0.02, 0.1), 0.0)


## Sandwolke (Ausweichen, Sturz).
func dust(at: Vector3, amount: float) -> void:
	_burst(at + Vector3.UP * 0.15, Vector3.UP, int(8 + amount * 14), 0.9, Vector2(0.6, 1.8), 80.0, Vector3(0, 0.4, 0), _mat("dust", Color(0.78, 0.62, 0.44, 0.23)), Vector2(0.25, 0.48), 0.48)


## Waffe zerbricht: Splitter, Funken, Staub.
func shatter(at: Vector3, metal: bool) -> void:
	if metal:
		sparks(at, Vector3.UP, true)
	_burst(at, Vector3.UP, 16, 0.9, Vector2(2.5, 6.0), 90.0, Vector3(0, -9.8, 0), _mat("chip", SeLook.IRON.darkened(0.2) if metal else SeLook.WOOD), Vector2(0.035, 0.11), 0.0)
	dust(at, 0.4)


## Blüten aus den Rängen über der ganzen Arena.
func petals() -> void:
	if _petals == null:
		_petals = GPUParticles3D.new()
		_petals.amount = 300
		_petals.lifetime = 6.0
		_petals.one_shot = true
		_petals.explosiveness = 0.35
		_petals.emitting = false
		_petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_petals.visibility_aabb = AABB(Vector3(-13, -9, -13), Vector3(26, 12, 26))
		_petals.position.y = 5.5
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(11, 2.5, 11)
		pm.gravity = Vector3(0, -2.2, 0)
		pm.damping_min = 0.6
		pm.damping_max = 1.2
		pm.initial_velocity_max = 1.2
		pm.spread = 180.0
		pm.angle_max = 360.0
		pm.angular_velocity_min = -160.0
		pm.angular_velocity_max = 160.0
		pm.scale_min = 0.6
		pm.scale_max = 1.3
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.6
		var tint := Gradient.new()
		tint.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		tint.colors = PackedColorArray([Color("7e1a18"), Color("a83028"), Color("c8705a")])
		var ramp := GradientTexture1D.new()
		ramp.gradient = tint
		pm.color_initial_ramp = ramp
		_petals.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.1, 0.14)
		var m := _mat("dust", Color(1.0, 0.98, 0.95, 1.0)).duplicate() as StandardMaterial3D
		m.albedo_texture = _mat("drop", Color.WHITE).albedo_texture
		m.particles_anim_h_frames = 1
		q.material = m
		_petals.draw_pass_1 = q
		add_child(_petals)
	_petals.show()
	_petals.restart()


## Neue Runde: Schwungspuren der alten Kämpfer vergessen, Blüten weg.
func forget() -> void:
	if _petals != null:
		_petals.hide()
	_trails.clear()


## Fleck im Sand (Decal), älteste verschwinden zuerst.
func splat(at: Vector3, size: float) -> void:
	var d := Decal.new()
	d.texture_albedo = _splat_tex[randi() % _splat_tex.size()]
	d.modulate = Color("6e120c")
	d.size = Vector3(size, 0.6, size)
	d.position = Vector3(at.x, 0.0, at.z)
	d.rotation.y = randf() * TAU
	d.cull_mask = GROUND_LAYER
	d.upper_fade = 0.1
	d.lower_fade = 0.1
	add_child(d)
	_splats.append(d)
	if _splats.size() > MAX_SPLATS:
		_splats.pop_front().queue_free()


## Ausbruch aus einem Pool: gleiche Einstellungen teilen sich Prozess-Material und Mesh, fertige Emitter werden
## wiederverwendet. Vorher baute jeder Treffer neue Partikel samt Verlaufstexturen (40–90 ms Ruckler je Treffer).
func _burst(at: Vector3, dir: Vector3, amount: int, life: float, vel: Vector2, spread: float, gravity: Vector3, mat: Material, size: Vector2, grow: float) -> void:
	amount = maxi(4, int(ceil(amount / 4.0)) * 4)
	var key := "%d|%d|%.2f|%s|%.0f|%s|%s|%.2f" % [mat.get_instance_id(), amount, life, vel, spread, gravity, size, grow]
	var free: Array = _pool.get(key, [])
	_pool[key] = free
	var p: GPUParticles3D
	if free.is_empty():
		p = _emitter(key, amount, life, vel, spread, gravity, mat, size, grow)
	else:
		p = free.pop_back()
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var up := Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT
	p.global_transform = Transform3D(Basis.looking_at(d, up), at)
	p.restart()


func _recycle(p: GPUParticles3D, key: String) -> void:
	_pool[key].append(p)


func _emitter(key: String, amount: int, life: float, vel: Vector2, spread: float, gravity: Vector3, mat: Material, size: Vector2, grow: float) -> GPUParticles3D:
	if not _kinds.has(key):
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3.FORWARD  # Emitter wird in Schlagrichtung gedreht
		pm.spread = spread
		pm.initial_velocity_min = vel.x
		pm.initial_velocity_max = vel.y
		pm.gravity = gravity
		pm.damping_min = 0.5
		pm.damping_max = 2.0
		pm.scale_min = 0.6
		pm.scale_max = 1.4
		var sc := Curve.new()
		sc.add_point(Vector2(0, 1.0))
		sc.add_point(Vector2(1, 1.0 + grow * 2.0 if grow > 0.0 else 0.2))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		pm.color_ramp = _fade
		var q := QuadMesh.new()
		q.size = Vector2(size.y, size.y) if grow > 0.0 else Vector2(size.x, size.y)
		q.material = mat
		_kinds[key] = [pm, q]
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(_recycle.bind(p, key))
	var bm := mat as BaseMaterial3D
	if bm != null and bm.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.process_material = _kinds[key][0]
	p.draw_pass_1 = _kinds[key][1]
	add_child(p)
	return p


func _mat(kind: String, c: Color) -> StandardMaterial3D:
	var key := kind + c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Tropfen, Funken und Splitter strecken sich in Flugrichtung (transform_align), Staub dreht sich zur Kamera
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if kind == "dust" else BaseMaterial3D.BILLBOARD_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 64
	g.height = 64
	var gr := Gradient.new()
	if kind == "dust":
		gr.set_color(0, Color(1, 1, 1, 0.8))
		gr.set_color(1, Color(1, 1, 1, 0))
	else:
		# harte Tuschekante
		gr.offsets = PackedFloat32Array([0.0, 0.82, 0.9])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.gradient = gr
	if kind != "chip":  # Splitter bleiben kantig
		m.albedo_texture = g
	if kind == "spark":
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = c * 2.0
	_mats[key] = m
	return m


## Fleck-Textur: Klecks mit Ausläufern und Tropfen (prozedural, einmal je Variante).
static func _make_splat(seed_i: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + seed_i
	var s := 96
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var blobs: Array[Vector3] = [Vector3(48, 48, 14)]
	for i in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(9, 26)
		blobs.append(Vector3(48 + cos(a) * r, 48 + sin(a) * r, rng.randf_range(3, 8)))
	for i in 12:
		var a := rng.randf() * TAU
		var r := rng.randf_range(26, 45)
		blobs.append(Vector3(48 + cos(a) * r, 48 + sin(a) * r, rng.randf_range(0.8, 2.6)))
	for y in s:
		for x in s:
			var v := 0.0
			for b in blobs:
				var d := Vector2(x, y).distance_to(Vector2(b.x, b.y))
				v = maxf(v, 1.0 - smoothstep(b.z - 2.5, b.z + 0.5, d))
			img.set_pixel(x, y, Color(1, 1, 1, v * 0.92))
	return ImageTexture.create_from_image(img)


# --- Schwungspuren -------------------------------------------------------------------

func update_trails(delta: float, fighters: Array[SeFighter]) -> void:
	_t += delta
	_trail_mesh.clear_surfaces()
	var any := false
	for f in fighters:
		if not is_instance_valid(f) or f.body == null or f.weapon.is_fists():
			continue
		var hist: Array = _trails.get(f, [])
		if f.attack_kind in [SeCombat.LIGHT, SeCombat.HEAVY] and (f.state == SeFighter.ACTIVE or (f.state == SeFighter.WINDUP and f.phase() > 0.8)):
			hist.append([f.body.weapon_tip(), f.body.weapon_base().lerp(f.body.weapon_tip(), 0.35), _t])
		while not hist.is_empty() and _t - float(hist[0][2]) > TRAIL_TIME:
			hist.pop_front()
		_trails[f] = hist
		if hist.size() < 2:
			continue
		if not any:
			_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			any = true
		var heavy := f.attack_kind == SeCombat.HEAVY
		var col := Color("f3e6c8") if not heavy else Color("f2c49a")
		for i in hist.size() - 1:
			var a0 := 1.0 - (_t - float(hist[i][2])) / TRAIL_TIME
			var a1 := 1.0 - (_t - float(hist[i + 1][2])) / TRAIL_TIME
			var c0 := Color(col, clampf(a0, 0.0, 1.0) * 0.75)
			var c1 := Color(col, clampf(a1, 0.0, 1.0) * 0.75)
			var t0: Vector3 = hist[i][0]
			var b0: Vector3 = hist[i][1]
			var t1: Vector3 = hist[i + 1][0]
			var b1: Vector3 = hist[i + 1][1]
			for v: Array in [[t0, c0], [b0, Color(c0, 0.0)], [t1, c1], [t1, c1], [b0, Color(c0, 0.0)], [b1, Color(c1, 0.0)]]:
				_trail_mesh.surface_set_color(v[1])
				_trail_mesh.surface_add_vertex(v[0])
	if any:
		_trail_mesh.surface_end()
