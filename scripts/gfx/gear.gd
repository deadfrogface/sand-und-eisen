class_name SeGear
extends RefCounted
## Waffen, Schilde und Helme aus dem Mesh-Baukasten. Waffen: Griff im Ursprung, Klinge entlang −Y.
## Schild: Scheibe um +Y (Halter dreht sie nach vorn). Helme sitzen auf dem Kopf-Gelenk.
## Liegt ein Modell in assets/gear/ (Tripo, Lage und Maß über tools/blender/prop_pack.py), wird es statt der Code-Form genutzt.

const MODELS := "res://assets/gear/%s.glb"
## Helmart → Modell (fehlt es, nimmt der Kämpfer den Grundhelm in seiner Metallfarbe)
const HELM_MODEL := {"galea": "helmet", "murmillo": "helmet", "secutor": "helmet_secutor", "thraex": "helmet_thraex"}

static var _scenes: Dictionary = {}


## Modell aus assets/gear/ oder null. Materialien werden zu prop.gdshader (Karten des Modells, tint färbt ein);
## die neuen Materialien stehen in meta "se_mats" (Aufblitzen, Abnutzung).
static func model(name: String, tint: Color = Color.WHITE) -> Node3D:
	if not _scenes.has(name):
		var path := MODELS % name
		_scenes[name] = load(path) if ResourceLoader.exists(path) else null
	var ps := _scenes[name] as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	var made: Array[ShaderMaterial] = []
	for node: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var m := SeLook.mat(tint, 0.0, 0.0, false)
			if src != null:
				if src.albedo_texture != null:
					m.set_shader_parameter("use_tex", true)
					m.set_shader_parameter("albedo_tex", src.albedo_texture)
					m.set_shader_parameter("tex_sat", 1.0)
				if src.normal_enabled and src.normal_texture != null:
					m.set_shader_parameter("use_nrm", true)
					m.set_shader_parameter("normal_tex", src.normal_texture)
				if src.roughness_texture != null:
					m.set_shader_parameter("use_rough", true)
					m.set_shader_parameter("rough_tex", src.roughness_texture)
					m.set_shader_parameter("use_metal", src.metallic_texture != null)
				elif src.metallic > 0.5:
					m.set_shader_parameter("metal", src.metallic)
			mi.set_surface_override_material(s, m)
			made.append(m)
	n.set_meta("se_mats", made)
	return n


## Farbe eines Code-Materials relativ zu einer Grundfarbe (färbt Modelle wie die Code-Form).
static func tint_of(m: ShaderMaterial, base: Color) -> Color:
	var v: Vector3 = m.get_shader_parameter("albedo")
	return Color(v.x / base.r, v.y / base.g, v.z / base.b)


static func weapon(id: String, metal: ShaderMaterial, wood: ShaderMaterial, leather: ShaderMaterial) -> Node3D:
	if id in ["sword", "club"]:
		var mdl := model(id)
		if mdl != null:
			return mdl
	var n := Node3D.new()
	match id:
		"sword":
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.16), Vector2(0.035, 0.15), Vector2(0.04, 0.12), Vector2(0.0, 0.1)]), 12), metal, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.1), Vector2(0.022, 0.1), Vector2(0.026, 0.0), Vector2(0.022, -0.07), Vector2(0.0, -0.07)]), 10), leather, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.06), Vector2(0.06, -0.065), Vector2(0.075, -0.09), Vector2(0.05, -0.11), Vector2(0.0, -0.11)]), 14, 1.3, 0.6), metal, n)
			# Gladius: blattförmig, Rautenquerschnitt (4 Segmente, flach gedrückt)
			var blade := SeMesh.lathe(SeMesh.p([Vector2(0.04, -0.11), Vector2(0.045, -0.3), Vector2(0.052, -0.5), Vector2(0.045, -0.62), Vector2(0.0, -0.74)]), 4, 1.0, 0.22)
			SeMesh.inst(blade, metal, n, Vector3.ZERO, Vector3(0, 45, 0))
		"club":
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.14), Vector2(0.05, 0.13), Vector2(0.045, 0.0), Vector2(0.055, -0.25), Vector2(0.085, -0.5),
				Vector2(0.075, -0.6), Vector2(0.11, -0.75), Vector2(0.1, -0.9), Vector2(0.06, -0.97), Vector2(0.0, -0.99)]), 12, 1.0, 0.9), wood, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.052, 0.1), Vector2(0.056, 0.05), Vector2(0.056, -0.05), Vector2(0.052, -0.1)]), 12), leather, n)
			var stud := SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.05), Vector2(0.03, 0.0), Vector2(0.025, -0.02), Vector2(0.0, -0.02)]), 8)
			for i in 7:
				var a := TAU * i / 7.0
				var y := -0.62 - 0.05 * (i % 3)
				var s := SeMesh.inst(stud, metal, n, Vector3(sin(a) * 0.1, y - 0.1, cos(a) * 0.1))
				s.look_at_from_position(s.position, s.position + Vector3(sin(a), 0, cos(a)), Vector3.UP)
				s.rotate_object_local(Vector3.RIGHT, -PI / 2.0)
		"head":
			# abgeschlagener Kopf: am Hals gehalten
			var sk := SeLook.mat(SeLook.SKIN_DARK, 0.0)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.05), Vector2(0.11, -0.08), Vector2(0.15, -0.17), Vector2(0.15, -0.27), Vector2(0.11, -0.36), Vector2(0.0, -0.38)]), 14), sk, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.0), Vector2(0.06, -0.01), Vector2(0.07, -0.06), Vector2(0.0, -0.06)]), 10), SeLook.mat(Color("5a0f0b"), 0.0), n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.2), Vector2(0.155, -0.21), Vector2(0.16, -0.33), Vector2(0.0, -0.34)]), 14), SeLook.mat(SeLook.INK, 0.0, 0.0), n)
		"bread":
			var crust := SeLook.mat(Color("b07a3a"), 0.0)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.1), Vector2(0.12, 0.08), Vector2(0.18, 0.03), Vector2(0.18, -0.02), Vector2(0.0, -0.03)]), 16, 1.4, 1.0), crust, n)
			for i in 3:
				SeMesh.inst(SeMesh.tube([Vector3(-0.06 + i * 0.06, 0.09, -0.1), Vector3(-0.06 + i * 0.06, 0.1, 0.1)] as Array[Vector3], [0.008, 0.008] as Array[float], 4), SeLook.mat(Color("e4cf9a"), 0.0, 0.0), n)
		"limb":
			# abgetrennter Unterarm als Knüppel: Hand oben (Griff), blutiges Ende unten
			var skin := SeLook.mat(SeLook.SKIN_DARK, 0.0)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.12), Vector2(0.05, 0.1), Vector2(0.055, 0.02), Vector2(0.045, -0.02)]), 10, 1.0, 1.3), skin, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.04, 0.0), Vector2(0.05, -0.2), Vector2(0.065, -0.45), Vector2(0.07, -0.62), Vector2(0.06, -0.68)]), 12), skin, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.065, -0.66), Vector2(0.07, -0.69), Vector2(0.05, -0.71), Vector2(0.0, -0.72)]), 12), SeLook.mat(Color("5a0f0b"), 0.0), n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.7), Vector2(0.018, -0.72), Vector2(0.016, -0.77), Vector2(0.0, -0.78)]), 6), SeLook.mat(Color("e8dcc0"), 0.0, 1.2), n)
	return n


## kind: Helmart des Trägers – der Spieler (galea) trägt den runden Schild, Gegner den eckigen, falls vorhanden.
static func shield(wood: ShaderMaterial, metal: ShaderMaterial, paint: ShaderMaterial, kind: String = "galea") -> Node3D:
	var mdl: Node3D = null
	if kind != "galea":
		mdl = model("shield_square")
	if mdl == null:
		mdl = model("shield")
	if mdl != null:
		return mdl
	var n := Node3D.new()
	# Parmula: leicht gewölbt, Bronzerand, Buckel in der Mitte, bemalter Ring
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.06), Vector2(0.2, 0.05), Vector2(0.38, 0.02), Vector2(0.42, 0.0), Vector2(0.4, -0.02), Vector2(0.0, -0.02)]), 32), wood, n)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.36, 0.035), Vector2(0.43, 0.012), Vector2(0.44, -0.01), Vector2(0.41, -0.025), Vector2(0.39, 0.0)]), 32), metal, n)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.26, 0.047), Vector2(0.3, 0.04), Vector2(0.3, 0.036), Vector2(0.26, 0.043)]), 32, 1.0, 1.0, 1.0, false), paint, n)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.16), Vector2(0.06, 0.14), Vector2(0.1, 0.09), Vector2(0.12, 0.06), Vector2(0.0, 0.05)]), 16), metal, n)
	return n


## Helmarten: galea (Spieler, Federbusch), secutor (glattes Ei), murmillo (breite Krempe, Fischkamm), thraex (Greifenkamm).
static func helmet(kind: String, metal: ShaderMaterial, crest: ShaderMaterial, ink: ShaderMaterial) -> Node3D:
	var own := String(HELM_MODEL.get(kind, "helmet"))
	var mdl := model(own)
	if mdl == null or own == "helmet" and kind != "galea":
		if mdl != null:
			mdl.free()
		mdl = model("helmet", tint_of(metal, SeLook.BRONZE))
	if mdl != null:
		return mdl
	var n := Node3D.new()
	match kind:
		"galea":
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.26), Vector2(0.1, 0.24), Vector2(0.17, 0.17), Vector2(0.2, 0.06), Vector2(0.2, -0.04), Vector2(0.24, -0.06), Vector2(0.24, -0.08), Vector2(0.19, -0.08)]), 24, 1.0, 1.1), metal, n)
			for side: float in [-1.0, 1.0]:
				SeMesh.inst(SeMesh.tube([Vector3(side * 0.19, -0.02, -0.05), Vector3(side * 0.17, -0.13, -0.1), Vector3(side * 0.12, -0.2, -0.12)] as Array[Vector3],
					[0.06, 0.07, 0.04] as Array[float], 10, 0.35, Vector3.FORWARD), metal, n)
			SeMesh.inst(SeMesh.tube(SeMesh.arc(Vector3(0, 0.05, 0.02), 0.22, -40.0, 200.0, 14), [0.02, 0.04, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.045, 0.04, 0.03, 0.01] as Array[float], 8, 0.6), metal, n)
			SeMesh.inst(SeMesh.tube(SeMesh.arc(Vector3(0, 0.1, 0.05), 0.27, -30.0, 215.0, 16), [0.03, 0.06, 0.08, 0.09, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.09, 0.09, 0.08, 0.07, 0.05, 0.02] as Array[float], 10, 0.38), crest, n)
			_eyes(n, ink, 0.17)
		"secutor":
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.25), Vector2(0.12, 0.22), Vector2(0.2, 0.12), Vector2(0.215, -0.02), Vector2(0.19, -0.14), Vector2(0.14, -0.2), Vector2(0.0, -0.21)]), 24, 1.0, 1.15, 1.15), metal, n)
			SeMesh.inst(SeMesh.tube(SeMesh.arc(Vector3(0, 0.04, 0.0), 0.25, -20.0, 190.0, 12), [0.01, 0.04, 0.055, 0.06, 0.06, 0.06, 0.06, 0.06, 0.055, 0.05, 0.04, 0.025, 0.01] as Array[float], 8, 0.25), crest, n)
			for side: float in [-1.0, 1.0]:
				SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.01), Vector2(0.025, 0.0), Vector2(0.0, -0.01)]), 10), ink, n, Vector3(side * 0.07, 0.02, -0.23), Vector3(90, 0, 0))
		"murmillo", "thraex":
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.25), Vector2(0.11, 0.23), Vector2(0.18, 0.15), Vector2(0.2, 0.0), Vector2(0.2, -0.06), Vector2(0.33, -0.08), Vector2(0.34, -0.1), Vector2(0.19, -0.1)]), 28, 1.0, 1.05), metal, n)
			# Gesichtsgitter
			for i in 5:
				var x := -0.1 + i * 0.05
				SeMesh.inst(SeMesh.tube([Vector3(x, 0.08, -0.2), Vector3(x, -0.08, -0.22), Vector3(x * 0.8, -0.22, -0.17)] as Array[Vector3], [0.008, 0.008, 0.008] as Array[float], 6), metal, n)
			SeMesh.inst(SeMesh.tube([Vector3(-0.12, 0.0, -0.215), Vector3(0, 0.0, -0.235), Vector3(0.12, 0.0, -0.215)] as Array[Vector3], [0.009, 0.009, 0.009] as Array[float], 6), metal, n)
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.1), Vector2(0.13, 0.08), Vector2(0.14, -0.1), Vector2(0.1, -0.2), Vector2(0.0, -0.2)]), 16, 1.0, 0.6, 1.0), ink, n, Vector3(0, -0.02, -0.05))
			if kind == "murmillo":
				SeMesh.inst(SeMesh.tube(SeMesh.arc(Vector3(0, 0.08, 0.06), 0.3, -10.0, 200.0, 14), [0.01, 0.06, 0.1, 0.12, 0.13, 0.13, 0.13, 0.12, 0.11, 0.1, 0.08, 0.06, 0.05, 0.03, 0.01] as Array[float], 8, 0.15), metal, n)
				SeMesh.inst(SeMesh.tube(SeMesh.arc(Vector3(0, 0.2, 0.06), 0.3, 40.0, 170.0, 8), [0.02, 0.05, 0.06, 0.06, 0.06, 0.06, 0.05, 0.04, 0.02] as Array[float], 8, 0.5), crest, n)
			else:
				var pts: Array[Vector3] = []
				var rad: Array[float] = []
				for i in 13:
					var k := float(i) / 12.0
					pts.append(Vector3(0, 0.22 + sin(k * PI * 1.1) * 0.22, 0.2 - k * 0.42 - pow(k, 3.0) * 0.1))
					rad.append(0.02 + sin(k * PI) * 0.05)
				SeMesh.inst(SeMesh.tube(pts, rad, 8, 0.45), metal, n)
				SeMesh.inst(SeMesh.tube(SeMesh.arc(Vector3(0, 0.05, 0.25), 0.12, 90.0, 260.0, 6), [0.03, 0.06, 0.07, 0.07, 0.06, 0.04, 0.02] as Array[float], 8, 0.5), crest, n)
	return n


static func _eyes(n: Node3D, ink: ShaderMaterial, depth: float) -> void:
	for side: float in [-1.0, 1.0]:
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.012), Vector2(0.03, 0.0), Vector2(0.0, -0.012)]), 10, 1.2, 1.0), ink, n, Vector3(side * 0.075, 0.0, -depth - 0.03), Vector3(90, 0, 0))
