class_name SeWorld
extends Node3D
## Die Arena (PBR, Sand- und Steinkarten von Poly Haven, CC0, Abendhimmel als HDRI): geharkter Sand, Podiumsmauer mit bemaltem Fries und Brüstung, zwei Tore,
## Feuerschalen mit flackerndem Licht, Banner, drei Ränge mit Publikum (MultiMesh, Bewegung im Shader), Arkaden oben,
## Sonnensegel. Formen im Code gebaut, Materialkarten aus assets/textures. Keine Physik – die Arena hält Kämpfer selbst im Kreis.

const TREAD := 0.85
const RISER := 0.45
const TIERS := [7, 7, 6]  # Sitzreihen je Rang
const AISLES := 12  # Treppengänge ohne Publikum
const SUN_SKY_YAW := 0.0  # dreht den Himmel, damit die Sonne im Bild zur Lichtrichtung passt

const TEX := "res://assets/textures/%s_%s.jpg"
const SKY := "res://assets/sky/kiara_7_late-afternoon_2k.hdr"

var _crowd_mat: ShaderMaterial
var _fires: Array[OmniLight3D] = []
var _fire_phase: Array[float] = []
var _r := 13.0
var _wall := 13.6
var _top_r := 0.0
var _top_y := 0.0
var _stones: Dictionary = {}
var _sun: DirectionalLight3D
var _env: Environment
var _sky: PanoramaSkyMaterial
var _grates: Array[Node3D] = []
var _gate_tween: Tween
var _dusk_tween: Tween
var dusk := 0.0  # 0 = Nachmittag, 1 = Dämmerung mit Fackelschein


func _ready() -> void:
	set_quality(SeQuality.level())


func build() -> void:
	_r = float(SeConfig.rules()["arenaRadius"])
	_wall = _r + 0.6
	_light()
	_ground()
	_podium()
	_gates()
	_braziers()
	_banners()
	_props()
	var rows := _cavea()
	_arcade()
	_velarium()
	_people(rows)


# --- Licht und Himmel -------------------------------------------------------------

func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-37, 40, 0)
	sun.light_color = Color("ffe2c0")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	# vier Stufen: scharfe Schatten an den Kämpfern, weiche an den Rängen
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.0
	sun.shadow_normal_bias = 1.2
	# Lichtbahnen durch den Staub unter dem Sonnensegel
	sun.light_volumetric_fog_energy = 1.4
	add_child(sun)
	# schwaches Gegenlicht von der Schattenseite: Figuren lösen sich vom Sand
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 220, 0)
	fill.light_color = Color("ccd9ef")
	fill.light_energy = 0.26
	fill.light_specular = 0.0
	fill.light_volumetric_fog_energy = 0.0
	add_child(fill)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = load(SKY)
	sm.energy_multiplier = 0.75
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.sky_rotation = Vector3(0, deg_to_rad(SUN_SKY_YAW), 0)
	# Umgebungslicht und Spiegelungen aus dem Himmel (Metall spiegelt den Abend)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.ambient_light_sky_contribution = 1.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_white = 6.0
	e.tonemap_exposure = 1.15
	# Kontakt-Schatten: Füße stehen im Sand, Rüstungsteile liegen am Körper
	e.ssao_radius = 0.9
	e.ssao_intensity = 2.2
	e.ssao_power = 1.6
	e.ssao_detail = 0.6
	e.ssao_light_affect = 0.15
	# warmes Streulicht vom hellen Sand auf Beine und Mauern
	e.ssil_radius = 4.0
	e.ssil_intensity = 0.7
	e.glow_intensity = 0.4
	e.glow_hdr_threshold = 1.3
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# nur feine Glanz-Stufen (die groben machten Blöcke auf dem hellen Sand)
	for i in 7:
		e.set_glow_level(i, 1.0 if i in [1, 2, 3] else 0.0)
	e.fog_enabled = true
	e.fog_light_color = Color("c99a7a")
	e.fog_density = 0.003
	e.fog_sky_affect = 0.0
	e.fog_sun_scatter = 0.25
	# Staub in der Luft: Sonnenbahnen und Fackelschein
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color("e8c9a0")
	e.volumetric_fog_anisotropy = 0.55
	e.volumetric_fog_length = 48.0
	e.volumetric_fog_ambient_inject = 0.15
	e.volumetric_fog_sky_affect = 0.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.95
	e.adjustment_contrast = 1.06
	env.environment = e
	add_child(env)
	_sun = sun
	_sky = sm
	_env = e
	set_quality(SeQuality.level())


## Grafikstufe (SeQuality) anwenden.
func set_quality(lv: int) -> void:
	if _env == null:
		return
	SeQuality.apply(get_viewport() if is_inside_tree() else null, _env, _sun, lv)


# --- Boden und Mauern ---------------------------------------------------------------

## Stein mit Materialkarten. kind: old_sandstone_02 (grobe Quader), white_sandstone_bricks (kleine Ziegel).
func _stone(c: Color, band: Vector2 = Vector2(-100, -100), kind: String = "old_sandstone_02", tiling: float = 0.45) -> ShaderMaterial:
	var key := "%s|%s|%s|%.2f" % [c.to_html(), band, kind, tiling]
	if _stones.has(key):
		return _stones[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/stone.gdshader")
	_maps(m, kind)
	# Farbe relativ zum Grundstein: die Karte trägt die Farbe, c hellt nur auf oder ab
	m.set_shader_parameter("albedo", Vector3(c.r / SeLook.STONE.r, c.g / SeLook.STONE.g, c.b / SeLook.STONE.b))
	m.set_shader_parameter("tiling", tiling)
	m.set_shader_parameter("band_lo", band.x)
	m.set_shader_parameter("band_hi", band.y)
	_stones[key] = m
	return m


static func _maps(m: ShaderMaterial, kind: String) -> void:
	m.set_shader_parameter("tex_albedo", load(TEX % [kind, "diff"]))
	m.set_shader_parameter("tex_normal", load(TEX % [kind, "nor_gl"]))
	m.set_shader_parameter("tex_arm", load(TEX % [kind, "arm"]))


func _ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sand.gdshader")
	_maps(m, "dense_sand")
	m.set_shader_parameter("albedo", Vector3(1.08, 0.98, 0.86))
	m.set_shader_parameter("radius", _wall)
	var cy := CylinderMesh.new()
	cy.top_radius = _wall + 0.2
	cy.bottom_radius = _wall + 0.2
	cy.height = 0.2
	cy.radial_segments = 96
	SeMesh.inst(cy, m, self, Vector3(0, -0.1, 0)).layers |= SeFx.GROUND_LAYER


func _podium() -> void:
	var w := _wall
	var wall := SeMesh.ring(SeMesh.p([Vector2(w, -0.1), Vector2(w, 2.4), Vector2(w - 0.22, 2.46), Vector2(w - 0.22, 2.75), Vector2(w + 0.8, 2.75)]), 128)
	SeMesh.inst(wall, _stone(SeLook.STONE, Vector2(1.55, 2.2)), self)
	# Brüstung mit Deckplatte
	var para := SeMesh.ring(SeMesh.p([Vector2(w - 0.1, 2.75), Vector2(w - 0.1, 3.25), Vector2(w - 0.16, 3.25), Vector2(w - 0.16, 3.38),
		Vector2(w + 0.32, 3.38), Vector2(w + 0.32, 3.25), Vector2(w + 0.26, 3.25), Vector2(w + 0.26, 2.75)]), 128)
	SeMesh.inst(para, _stone(SeLook.STONE.lightened(0.12)), self)
	# Sockel: dunkler, vom Sand verschmutzt
	SeMesh.inst(SeMesh.ring(SeMesh.p([Vector2(w - 0.12, -0.1), Vector2(w - 0.12, 0.35), Vector2(w, 0.42)]), 128), _stone(SeLook.STONE.darkened(0.3)), self)


func _gates() -> void:
	var stone := _stone(SeLook.STONE.lightened(0.05))
	# Tordurchgang: fast schwarz, ohne Umgebungslicht (wirkt tief)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("0b0807")
	var wood := _stone(SeLook.STONE.darkened(0.45), Vector2(-100, -100), "weathered_planks", 1.6)
	var iron := SeLook.mat(SeLook.IRON.darkened(0.45), 0.8)
	for a: float in [PI * 0.5, PI * 1.5]:
		var g := Node3D.new()
		g.position = Vector3(sin(a), 0, cos(a)) * (_wall - 0.05)
		g.rotation.y = a - PI * 0.5  # lokales z = entlang der Mauer, lokales x = nach außen
		add_child(g)
		var box := BoxMesh.new()
		box.size = Vector3(0.3, 3.3, 3.4)
		SeMesh.inst(box, dark, g, Vector3(0.1, 1.55, 0))
		for side: float in [-1.0, 1.0]:
			var pil := BoxMesh.new()
			pil.size = Vector3(0.7, 3.4, 0.7)
			SeMesh.inst(pil, stone, g, Vector3(-0.2, 1.6, side * 2.0))
			var cap := BoxMesh.new()
			cap.size = Vector3(0.85, 0.25, 0.85)
			SeMesh.inst(cap, stone, g, Vector3(-0.2, 3.4, side * 2.0))
		var arch := SeMesh.tube(SeMesh.arc(Vector3.ZERO, 1.65, 0.0, 180.0, 16), _const(17, 0.22), 8, 1.6, Vector3.RIGHT)
		SeMesh.inst(arch, stone, g, Vector3(-0.2, 2.6, 0))
		var lintel := BoxMesh.new()
		lintel.size = Vector3(0.9, 0.5, 4.9)
		SeMesh.inst(lintel, stone, g, Vector3(-0.2, 4.65, 0))
		# Gittertor aus Holz mit Eisenbändern
		var grate := Node3D.new()
		g.add_child(grate)
		_grates.append(grate)
		for i in 9:
			var bar := BoxMesh.new()
			bar.size = Vector3(0.12, 2.7, 0.14)
			SeMesh.inst(bar, wood, grate, Vector3(-0.22, 1.35, -1.4 + i * 0.35))
		for y: float in [0.6, 1.5, 2.4]:
			var band := BoxMesh.new()
			band.size = Vector3(0.08, 0.12, 3.0)
			SeMesh.inst(band, iron, grate, Vector3(-0.3, y, 0))


## Fallgitter hochziehen, Kämpfer hereinlassen, wieder schließen.
func open_gates() -> void:
	if _gate_tween != null:
		_gate_tween.kill()
	_gate_tween = create_tween()
	for up: bool in [true, false]:
		_gate_tween.set_parallel(false)
		for i in _grates.size():
			var step := _gate_tween.tween_method(_lift.bind(_grates[i]), 0.0 if up else 1.0, 1.0 if up else 0.0, 0.7 if up else 0.45)
			step.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if up else Tween.EASE_IN)
			if i == 0:
				_gate_tween.set_parallel(true)
		_gate_tween.set_parallel(false)
		if up:
			_gate_tween.tween_interval(2.6)


## Gitter verschwindet nach oben im Sturz (zusammengeschoben, damit nichts über dem Tor herausragt).
func _lift(v: float, grate: Node3D) -> void:
	grate.scale.y = lerpf(1.0, 0.12, v)
	grate.position.y = 2.7 * (1.0 - grate.scale.y)


## Tageszeit weich ändern (Sekunden; 0 = sofort).
func set_dusk(v: float, seconds: float) -> void:
	if _dusk_tween != null:
		_dusk_tween.kill()
	if seconds <= 0.0:
		_apply_dusk(v)
		return
	_dusk_tween = create_tween()
	_dusk_tween.tween_method(_apply_dusk, dusk, v, seconds)


func _apply_dusk(v: float) -> void:
	dusk = v
	_sun.light_color = Color("ffe2c0").lerp(Color("ff9152"), v)
	_sun.light_energy = lerpf(1.05, 0.62, v)
	_sun.rotation_degrees.x = lerpf(-37.0, -27.0, v)
	_sky.energy_multiplier = lerpf(0.75, 0.4, v)
	_env.ambient_light_energy = lerpf(0.9, 0.85, v)
	_env.fog_light_color = Color("c99a7a").lerp(Color("7a4030"), v)


static func _const(n: int, v: float) -> Array[float]:
	var out: Array[float] = []
	for i in n:
		out.append(v)
	return out


# --- Feuer und Banner ---------------------------------------------------------------

func _braziers() -> void:
	var bronze := SeLook.mat(SeLook.BRONZE, 0.85, 1.8)
	var dark := SeLook.mat(SeLook.BRONZE_DARK, 0.6, 1.4)
	var bowl := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.0), Vector2(0.12, 0.02), Vector2(0.32, 0.18), Vector2(0.42, 0.36), Vector2(0.38, 0.36), Vector2(0.28, 0.24), Vector2(0.0, 0.22)]), 16)
	var coal := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.34), Vector2(0.34, 0.3), Vector2(0.0, 0.28)]), 12)
	var glow := SeLook.mat(Color("ff7a2a"), 0.0, 0.0, true, 1.2)
	var fire_mat := ShaderMaterial.new()
	fire_mat.shader = load("res://shaders/fire.gdshader")
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		if absf(sin(a)) > 0.97:
			continue  # über den Toren
		var b := Node3D.new()
		b.position = Vector3(sin(a), 0, cos(a)) * (_wall + 0.1) + Vector3(0, 3.38, 0)
		add_child(b)
		for k in 3:
			var la := TAU * k / 3.0
			var leg := SeMesh.tube([Vector3(sin(la) * 0.32, 0.0, cos(la) * 0.32), Vector3(sin(la) * 0.2, 0.35, cos(la) * 0.2), Vector3(sin(la) * 0.12, 0.62, cos(la) * 0.12)] as Array[Vector3],
				[0.03, 0.025, 0.03] as Array[float], 6)
			SeMesh.inst(leg, dark, b)
		SeMesh.inst(bowl, bronze, b, Vector3(0, 0.6, 0))
		SeMesh.inst(coal, glow, b, Vector3(0, 0.6, 0))
		var p := GPUParticles3D.new()
		p.amount = 28
		p.lifetime = 0.7
		p.preprocess = 1.0
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3.UP
		pm.spread = 12.0
		pm.initial_velocity_min = 1.0
		pm.initial_velocity_max = 1.9
		pm.gravity = Vector3(0, 0.6, 0)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.18
		pm.scale_min = 0.7
		pm.scale_max = 1.3
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.6))
		sc.add_point(Vector2(0.25, 1.0))
		sc.add_point(Vector2(1, 0.1))
		var sct := CurveTexture.new()
		sct.curve = sc
		pm.scale_curve = sct
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 1))
		ramp.set_color(1, Color(1, 1, 1, 0))
		var rt := GradientTexture1D.new()
		rt.gradient = ramp
		pm.color_ramp = rt
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.45, 0.65)
		q.material = fire_mat
		p.draw_pass_1 = q
		p.position = Vector3(0, 0.98, 0)
		b.add_child(p)
		var l := OmniLight3D.new()
		l.light_color = Color("ff9a4a")
		l.light_energy = 2.2
		l.omni_range = 7.0
		l.position = Vector3(0, 1.4, 0) - Vector3(sin(a), 0, cos(a)) * 0.6
		b.add_child(l)
		_fires.append(l)
		_fire_phase.append(i * 1.7)


func _cloth(a: Color, b: Color, stripes: float, wave: float, translucent: float = 0.55, folds: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cloth.gdshader")
	m.set_shader_parameter("color_a", Vector3(a.r, a.g, a.b))
	m.set_shader_parameter("color_b", Vector3(b.r, b.g, b.b))
	m.set_shader_parameter("stripes", stripes)
	m.set_shader_parameter("wave", wave)
	m.set_shader_parameter("translucent", translucent)
	m.set_shader_parameter("folds", folds)
	return m


func _banners() -> void:
	var red := _cloth(SeLook.BLOOD_RED.darkened(0.35), SeLook.BLOOD_RED.darkened(0.3), 1.0, 0.08, 0.0, 5.0)
	var ochre := _cloth(Color("7e5420"), Color("6e4818"), 1.0, 0.08, 0.0, 5.0)
	var trim := SeLook.mat(SeLook.BRONZE, 0.8, 1.2)
	var sheet := SeMesh.sheet(1.0, 1.9, 3, 6)
	var rod := SeMesh.tube([Vector3(-0.6, 0, 0), Vector3(0.6, 0, 0)] as Array[Vector3], [0.03, 0.03] as Array[float], 6, 1.0, Vector3.UP)
	for i in 12:
		var a := TAU * i / 12.0
		if absf(sin(a)) > 0.97:
			continue
		var n := Node3D.new()
		n.position = Vector3(sin(a), 0, cos(a)) * (_wall - 0.04) + Vector3(0, 2.35, 0)
		n.rotation.y = a + PI
		add_child(n)
		SeMesh.inst(sheet, red if i % 2 == 0 else ochre, n)
		SeMesh.inst(rod, trim, n)


## Statuen auf den Torpfeilern, Waffenständer neben den Toren – nur wenn die Modelle da sind (assets/gear, Tripo).
func _props() -> void:
	for a: float in [PI * 0.5, PI * 1.5]:
		var g := Node3D.new()
		g.position = Vector3(sin(a), 0, cos(a)) * (_wall - 0.05)
		g.rotation.y = a - PI * 0.5  # lokales x = nach außen, Modelle schauen nach +Z → zur Mitte drehen
		add_child(g)
		for side: float in [-1.0, 1.0]:
			var st := SeGear.model("statue")
			if st != null:
				st.position = Vector3(-0.2, 4.9, side * 1.9)  # oben auf dem Torsturz
				st.rotation.y = -PI * 0.5
				g.add_child(st)
			var rack := SeGear.model("rack")
			if rack != null:
				rack.position = Vector3(-1.02, 0.0, side * 3.4)  # Mauerfläche liegt bei x ≈ −0.55
				rack.rotation.y = -PI * 0.5
				g.add_child(rack)


# --- Ränge, Arkaden, Sonnensegel -------------------------------------------------------

## Baut die Sitzstufen; Rückgabe: Liste der Sitzreihen [radius, höhe].
func _cavea() -> Array[Vector2]:
	var rows: Array[Vector2] = []
	var pts: Array = [Vector2(_wall + 0.26, 2.75)]
	var r := _wall + 0.26
	var y := 2.75
	pts.append(Vector2(r + 1.0, y))
	r += 1.0
	var bands: Array[Vector2] = []
	for t in TIERS.size():
		for s in int(TIERS[t]):
			y += RISER
			# vorstehende Stufenkante (Schattenlinie unter jeder Sitzreihe)
			pts.append(Vector2(r, y - 0.07))
			pts.append(Vector2(r - 0.05, y - 0.06))
			pts.append(Vector2(r - 0.05, y))
			r += TREAD
			pts.append(Vector2(r, y))
			rows.append(Vector2(r - TREAD * 0.55, y))
		if t < TIERS.size() - 1:
			bands.append(Vector2(y + 0.35, y + 0.95))
			y += 1.3
			pts.append(Vector2(r, y))
			r += 1.3
			pts.append(Vector2(r, y))
	_top_r = r
	_top_y = y
	var cav := SeMesh.ring(SeMesh.p(pts), 240)
	_noshadow(SeMesh.inst(cav, _stone(SeLook.STONE.darkened(0.06), Vector2(-100, -100), "white_sandstone_bricks", 0.55), self))
	# Rangmauern mit rotem Band
	for b in bands:
		var m := _stone(SeLook.STONE.darkened(0.06), b, "white_sandstone_bricks", 0.55)
		var lo := b.x - 0.35
		var rad := _radius_at(pts, lo)
		SeMesh.inst(SeMesh.ring(SeMesh.p([Vector2(rad - 0.01, lo), Vector2(rad - 0.01, lo + 1.3)]), 160), m, self)
	# Treppengänge: hellere Stufenkanten
	var stair := _stone(SeLook.STONE.lightened(0.1), Vector2(-100, -100), "white_sandstone_bricks", 0.9)
	for i in AISLES:
		var a := TAU * (i + 0.5) / AISLES
		var sw := 0.55 / ((_wall + _top_r) * 0.5)
		SeMesh.inst(SeMesh.ring(SeMesh.p(pts), 2, a - sw, a + sw), stair, self, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(0.998, 1, 0.998))
	return rows


func _noshadow(m: MeshInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _radius_at(pts: Array, y: float) -> float:
	var out := 0.0
	for v: Vector2 in pts:
		if absf(v.y - y) < 0.01:
			out = maxf(out, v.x)
	return out


func _arcade() -> void:
	var stone := _stone(SeLook.STONE.lightened(0.08))
	var r := _top_r + 0.6
	var floor_ := SeMesh.ring(SeMesh.p([Vector2(_top_r, _top_y), Vector2(r + 1.2, _top_y)]), 160)
	SeMesh.inst(floor_, stone, self)
	var col := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.0), Vector2(0.42, 0.0), Vector2(0.42, 0.18), Vector2(0.34, 0.26), Vector2(0.3, 0.4),
		Vector2(0.28, 1.2), Vector2(0.26, 3.1), Vector2(0.3, 3.14), Vector2(0.3, 3.18), Vector2(0.34, 3.25), Vector2(0.44, 3.4), Vector2(0.44, 3.55), Vector2(0.0, 3.55)]), 20)
	var n := 56
	var arch := SeMesh.tube(SeMesh.arc(Vector3.ZERO, 1.0, 0.0, 180.0, 20), _const(21, 0.2), 10, 1.4, Vector3.RIGHT)
	for i in n:
		var a := TAU * i / n
		var pos := Vector3(sin(a), 0, cos(a)) * r + Vector3(0, _top_y, 0)
		SeMesh.inst(col, stone, self, pos)
		var am := TAU * (i + 0.5) / n
		var chord := 2.0 * r * sin(PI / n)
		var node := SeMesh.inst(arch, stone, self, Vector3(sin(am), 0, cos(am)) * r * cos(PI / n) + Vector3(0, _top_y + 3.55, 0))
		node.rotation.y = am + PI * 0.5
		node.scale = Vector3(1, 0.6, chord * 0.5)
	var top := SeMesh.ring(SeMesh.p([Vector2(r - 0.5, _top_y + 4.2), Vector2(r - 0.5, _top_y + 5.4), Vector2(r - 0.7, _top_y + 5.5),
		Vector2(r - 0.7, _top_y + 5.75), Vector2(r + 0.7, _top_y + 5.75)]), 160)
	SeMesh.inst(top, _stone(SeLook.STONE.lightened(0.08), Vector2(_top_y + 4.45, _top_y + 5.15)), self)
	var under := SeMesh.ring(SeMesh.p([Vector2(r + 0.7, _top_y + 4.2), Vector2(r - 0.5, _top_y + 4.2)]), 160)
	SeMesh.inst(under, stone, self)


func _velarium() -> void:
	var r0 := _top_r + 0.6
	var y0 := _top_y + 7.5
	var n := 16
	var mast := SeLook.mat(SeLook.WOOD.darkened(0.2), 0.0, 1.4)
	var rope := SeLook.mat(Color("5a4636"), 0.0, 0.0)
	for i in n:
		var a := TAU * (i + 0.5) / n
		var out := Vector3(sin(a), 0, cos(a))
		var tan := Vector3(cos(a), 0, -sin(a))
		var start := out * r0 + Vector3(0, y0, 0)
		var dir := (-out * 0.93 + Vector3(0, -0.36, 0)).normalized()
		var length := 12.5
		var node := Node3D.new()
		node.transform = Transform3D(Basis(tan, -dir, tan.cross(-dir)), start)
		add_child(node)
		var w := TAU * (r0 - length * 0.4) / n * 0.94
		var mat := _cloth(SeLook.BLOOD_RED if i % 2 == 0 else SeLook.LINEN, SeLook.LINEN if i % 2 == 0 else Color("c9b48a"), 3.0, 0.25)
		var sail := SeMesh.inst(SeMesh.sheet(w, length, 8, 10, 0.9), mat, node)
		sail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ma := TAU * i / n
		var mpos := Vector3(sin(ma), 0, cos(ma)) * (r0 + 0.2)
		SeMesh.inst(SeMesh.tube([mpos + Vector3(0, _top_y + 5.7, 0), mpos + Vector3(0, y0 + 1.5, 0)] as Array[Vector3], [0.13, 0.1] as Array[float], 6, 1.0, Vector3.RIGHT), mast, self)
		var end := start + dir * length
		_noshadow(SeMesh.inst(SeMesh.tube([mpos + Vector3(0, y0 + 1.4, 0), (mpos + Vector3(0, y0 + 1.4, 0)).lerp(end, 0.5) + Vector3(0, -0.4, 0), end] as Array[Vector3],
			[0.025, 0.025, 0.025] as Array[float], 4, 1.0, Vector3.RIGHT), rope, self))


# --- Publikum --------------------------------------------------------------------------

## Eine Karte je Zuschauer (Bild aus assets/crowd/, gebacken mit tools/bake_crowd.gd). Die Box ist so breit wie hoch,
## weil sich die Karte zur Kamera dreht.
func _card() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for uv: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]:
		st.set_uv(uv)
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3(uv.x - 0.5, 1.0 - uv.y, 0.0))
	var mesh := st.commit()
	var c := SePeople.CELL
	mesh.custom_aabb = AABB(Vector3(-c.x * 0.5, c.z, -c.x * 0.5), Vector3(c.x, c.y + 0.3, c.x))
	return mesh


func _people(rows: Array[Vector2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_crowd_mat = ShaderMaterial.new()
	_crowd_mat.shader = load("res://shaders/crowd.gdshader")
	_crowd_mat.set_shader_parameter("mask_tex", load("res://assets/crowd/people_mask.png"))
	_crowd_mat.set_shader_parameter("normal_tex", load("res://assets/crowd/people_normal.png"))
	_crowd_mat.set_shader_parameter("cell", SePeople.CELL)
	var mesh := _card()
	var cloth: Array[Color] = [SeLook.BLOOD_RED.darkened(0.1), Color("b8a98a"), Color("6b5a3a"), Color("9a6a34"), Color("4f4236"), Color("a89878"), Color("6e3426"), Color("7a6e48"), Color("3e3a34"), Color("5a4a6a").darkened(0.3), Color("8a4a2a")]
	var skins: Array[Color] = [SeLook.SKIN, SeLook.SKIN_DARK, Color("d9a47a"), Color("a87650"), Color("7a4a30")]
	var xfs: Array[Transform3D] = []
	var gap := 0.75 / ((_wall + _top_r) * 0.5)
	for row in rows:
		var n := int(TAU * row.x / 0.58)
		for k in n:
			var a := TAU * (k + rng.randf_range(-0.2, 0.2)) / n
			var aisle := fposmod(a * AISLES / TAU - 0.5, 1.0)
			if minf(aisle, 1.0 - aisle) * TAU / AISLES < gap or rng.randf() < 0.1:
				continue
			var s := rng.randf_range(0.9, 1.1)
			var b := Basis(Vector3.UP, a + rng.randf_range(-0.3, 0.3)).scaled(Vector3(s, s * rng.randf_range(0.92, 1.08), s))
			xfs.append(Transform3D(b, Vector3(sin(a), 0, cos(a)) * (row.x + rng.randf_range(-0.12, 0.12)) + Vector3(0, row.y, 0)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, skins[rng.randi() % skins.size()])
		var c := cloth[rng.randi() % cloth.size()]
		mm.set_instance_custom_data(i, Color(c.r, c.g, c.b, rng.randf()))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = _crowd_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


## Publikum je nach Stimmung (0..3): hüpfen, Arme hoch. Feuer flackert.
func animate(mood: int, t: float) -> void:
	if _crowd_mat != null:
		var amp := [0.02, 0.07, 0.15, 0.26][mood] as float
		var spd := 3.0 + mood * 2.5
		var cheer := [0.0, 0.25, 0.6, 1.0][mood] as float
		_crowd_mat.set_shader_parameter("amp", amp)
		_crowd_mat.set_shader_parameter("speed", spd)
		_crowd_mat.set_shader_parameter("cheer", cheer)
	for i in _fires.size():
		var ph := _fire_phase[i]
		_fires[i].light_energy = (2.0 + sin(t * 11.0 + ph) * 0.3 + sin(t * 23.0 + ph * 2.0) * 0.2) * (1.0 + dusk * 2.2)
