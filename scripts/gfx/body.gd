class_name SeBody
extends Node3D
## Gladiator aus Drehkörpern mit Gelenk-Skelett (heroische Proportionen: breite Schultern, kräftige Arme) und
## prozeduraler Animation: Kampfhaltung, Laufen, Ausholen/Schlagen (leicht seitlich, schwer von oben), Blocken,
## Schildstoß, Ausweichen, Taumeln, Fallen. Blickrichtung −Z, Waffe rechts, Schild links.

const KINDS := {
	"galea": {"metal": SeLook.BRONZE, "crest": SeLook.BLOOD_RED, "manica": true, "greave": "left"},
	"secutor": {"metal": Color("6f6a60"), "crest": SeLook.BRONZE_DARK, "manica": true, "greave": "left"},
	"murmillo": {"metal": SeLook.BRONZE, "crest": Color("e4d6b4"), "manica": true, "greave": "left"},
	"thraex": {"metal": SeLook.BRONZE_DARK, "crest": Color("2c2620"), "manica": true, "greave": "both"},
}

var kind := "galea"
var j: Dictionary = {}  # Gelenkname → Node3D
var mats: Array[ShaderMaterial] = []
var weapon_mats: Dictionary = {}  # metal, wood, leather
var cloth := SeLook.BLOOD_RED
var skin := SeLook.SKIN
var _walk := 0.0
var _weapon_node: Node3D
var _weapon_id := ""
var _shield_node: Node3D
var missing: Array[String] = []
var broken: Array[String] = []
var _helm: Node3D
var _grip_r: Node3D
var _grip_l: Node3D
var _stump_mat: ShaderMaterial
var _bone_mat: ShaderMaterial
## Kämpfer kippt beim Tod um (SeRig hat eine Sterbe-Animation und braucht das nicht)
var tilt_on_death := true


func build(p_kind: String, p_cloth: Color, p_skin: Color) -> void:
	kind = p_kind
	cloth = p_cloth
	skin = p_skin
	var k: Dictionary = KINDS[kind]
	var m_skin := _m(skin, 0.0)
	var m_cloth := _m(cloth, 0.0)
	var m_linen := _m(SeLook.LINEN, 0.0)
	var m_metal := _m(k["metal"], 0.85)
	var m_leather := _m(SeLook.LEATHER, 0.1)
	var m_crest := _m(k["crest"], 0.0)
	var m_ink := _m(SeLook.INK, 0.0, 0.0)
	weapon_mats = {"metal": _m(SeLook.IRON, 0.9), "wood": _m(SeLook.WOOD, 0.0), "leather": m_leather, "paint": _m(cloth, 0.0)}

	var hips := _joint("hips", self, Vector3(0, 1.0, 0))
	# Lendenschurz (subligaculum) und breiter Gürtel (balteus)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.17, 0.08), Vector2(0.2, 0.0), Vector2(0.23, -0.12), Vector2(0.25, -0.24), Vector2(0.0, -0.24)]), 20, 1.25, 0.9), m_cloth, hips)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.185, 0.14), Vector2(0.2, 0.12), Vector2(0.205, 0.04), Vector2(0.19, 0.02)]), 24, 1.25, 0.95, 1.0, false), m_metal, hips)
	SeMesh.inst(SeMesh.tube([Vector3(0, 0.04, -0.2), Vector3(0, -0.15, -0.24), Vector3(0, -0.36, -0.22)] as Array[Vector3], [0.09, 0.1, 0.09] as Array[float], 10, 0.2, Vector3.FORWARD), m_cloth, hips)
	var spine := _joint("spine", hips, Vector3(0, 0.1, 0))
	var chest := _joint("chest", spine, Vector3(0, 0.18, 0))
	# Rumpf: schmale Taille, breite Brust, Brustmuskeln vorn gewölbt
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, -0.22), Vector2(0.15, -0.2), Vector2(0.16, -0.08), Vector2(0.185, 0.08), Vector2(0.21, 0.22),
		Vector2(0.2, 0.32), Vector2(0.16, 0.4), Vector2(0.07, 0.44), Vector2(0.0, 0.45)]), 24, 1.45, 0.82, 1.18), m_skin, chest)
	# Bauchlinie und Brustlinie in Tusche (angedeutete Muskeln)
	SeMesh.inst(SeMesh.tube([Vector3(-0.13, 0.17, -0.19), Vector3(0, 0.13, -0.215), Vector3(0.13, 0.17, -0.19)] as Array[Vector3], [0.006, 0.008, 0.006] as Array[float], 5), m_ink, chest)
	SeMesh.inst(SeMesh.tube([Vector3(0, 0.12, -0.215), Vector3(0, -0.02, -0.19), Vector3(0, -0.16, -0.16)] as Array[Vector3], [0.006, 0.006, 0.005] as Array[float], 5), m_ink, chest)
	for y: float in [0.02, -0.08]:
		SeMesh.inst(SeMesh.tube([Vector3(-0.08, y, -0.18), Vector3(0, y - 0.01, -0.195), Vector3(0.08, y, -0.18)] as Array[Vector3], [0.004, 0.005, 0.004] as Array[float], 5), m_ink, chest)
	var neck := _joint("neck", chest, Vector3(0, 0.42, 0))
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.075, 0.0), Vector2(0.07, 0.1), Vector2(0.0, 0.12)]), 12, 1.1, 1.0), m_skin, neck)
	var head := _joint("head", neck, Vector3(0, 0.15, 0))
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.2), Vector2(0.12, 0.17), Vector2(0.155, 0.08), Vector2(0.15, -0.02), Vector2(0.11, -0.1), Vector2(0.0, -0.12)]), 16, 0.95, 1.05, 1.08), m_skin, head)
	var helm := SeGear.helmet(kind, m_metal, m_crest, m_ink)
	_adopt(helm)
	_helm = helm
	head.add_child(helm)
	helm.position = Vector3(0, 0.03, 0)
	for side: String in ["R", "L"]:
		var sx := 1.0 if side == "R" else -1.0
		var sh := _joint("shoulder" + side, chest, Vector3(0.29 * sx, 0.33, 0))
		# Deltamuskel, Oberarm mit Bizeps
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.1), Vector2(0.1, 0.06), Vector2(0.11, -0.04), Vector2(0.08, -0.12), Vector2(0.0, -0.13)]), 14), m_skin, sh)
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.075, -0.02), Vector2(0.085, -0.12), Vector2(0.075, -0.24), Vector2(0.06, -0.31), Vector2(0.0, -0.33)]), 14, 1.0, 1.0, 1.25), m_skin, sh)
		var el := _joint("elbow" + side, sh, Vector3(0, -0.3, 0))
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.03), Vector2(0.065, 0.0), Vector2(0.07, -0.08), Vector2(0.05, -0.24), Vector2(0.04, -0.28), Vector2(0.0, -0.3)]), 14), m_skin, el)
		if side == "R" and bool(k["manica"]):
			for i in 5:
				var y := -0.02 - i * 0.055
				var r := 0.078 - i * 0.004
				SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r - 0.005, 0.03), Vector2(r + 0.012, 0.022), Vector2(r + 0.012, -0.022), Vector2(r - 0.005, -0.03)]), 14, 1.0, 1.0, 1.0, false), m_metal if kind != "secutor" else m_linen, el, Vector3(0, y, 0))
		else:
			for i in 3:
				SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.05, 0.02), Vector2(0.062, 0.0), Vector2(0.05, -0.02)]), 12, 1.0, 1.0, 1.0, false), m_linen, el, Vector3(0, -0.17 - i * 0.035, 0))
		var hand := _joint("hand" + side, el, Vector3(0, -0.3, 0))
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.03), Vector2(0.06, 0.0), Vector2(0.065, -0.06), Vector2(0.045, -0.1), Vector2(0.0, -0.11)]), 12, 1.0, 1.25), m_skin, hand)
		var hip := _joint("hip" + side, hips, Vector3(0.12 * sx, -0.06, 0))
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.04), Vector2(0.11, 0.0), Vector2(0.115, -0.12), Vector2(0.095, -0.3), Vector2(0.07, -0.43), Vector2(0.0, -0.46)]), 14, 1.0, 1.0, 1.2), m_skin, hip)
		var knee := _joint("knee" + side, hip, Vector3(0, -0.45, 0))
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.03), Vector2(0.07, 0.0), Vector2(0.078, -0.12), Vector2(0.05, -0.36), Vector2(0.045, -0.42), Vector2(0.0, -0.44)]), 14, 1.0, 1.0, 1.15), m_skin, knee)
		var greave := String(k["greave"])
		if greave == "both" or (greave == "left" and side == "L"):
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.075, 0.06), Vector2(0.095, 0.02), Vector2(0.092, -0.12), Vector2(0.065, -0.34), Vector2(0.06, -0.4)]), 16, 1.0, 1.0, 1.3, false), m_metal, knee)
		else:
			for i in 4:
				SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.058, 0.02), Vector2(0.07, 0.0), Vector2(0.058, -0.02)]), 12, 1.0, 1.0, 1.0, false), m_linen, knee, Vector3(0, -0.2 - i * 0.04, 0))
		var foot := _joint("foot" + side, knee, Vector3(0, -0.44, 0))
		SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.04), Vector2(0.055, 0.03), Vector2(0.06, -0.02), Vector2(0.0, -0.035)]), 12, 1.0, 1.0, 2.6), m_leather, foot, Vector3(0, -0.01, -0.03))
	_shield_node = _joint("shield", chest, Vector3(-0.35, 0.05, -0.3))
	var s := SeGear.shield(weapon_mats["wood"], m_metal, weapon_mats["paint"], kind)
	_adopt(s)
	_shield_node.add_child(s)
	s.rotation_degrees.x = -90.0
	var grip := _joint("grip", j["handR"], Vector3(0, -0.06, -0.02))
	grip.rotation_degrees = Vector3(90, 0, 0)
	var grip_l := _joint("gripL", j["handL"], Vector3(0, -0.06, -0.02))
	grip_l.rotation_degrees = Vector3(90, 0, 0)
	_grip_r = grip
	_grip_l = grip_l
	_stump_mat = _m(Color("5a0f0b"), 0.0, 1.6)
	_bone_mat = _m(Color("e8dcc0"), 0.0, 1.2)


func _m(c: Color, metal: float, outline: float = 2.2) -> ShaderMaterial:
	var m := SeLook.mat(c, metal, outline, false)
	mats.append(m)
	return m


func _joint(n: String, parent: Node3D, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = n
	node.position = pos
	parent.add_child(node)
	j[n] = node
	return node


func set_weapon(id: String) -> void:
	_update_grip()
	if id == _weapon_id:
		return
	if missing.has("armR") and missing.has("armL"):
		id = "fists"
	_weapon_id = id
	if _weapon_node != null:
		_weapon_node.queue_free()
		_weapon_node = null
	if id == "fists":
		return
	_weapon_node = SeGear.weapon(id, weapon_mats["metal"], weapon_mats["wood"], weapon_mats["leather"])
	_adopt(_weapon_node)
	(j["grip"] as Node3D).add_child(_weapon_node)


func set_shield(on: bool) -> void:
	_shield_node.visible = on


func set_flash(v: float) -> void:
	for m in mats:
		m.set_shader_parameter("flash", v)


func set_wear(w: float) -> void:
	for k: String in ["metal", "wood", "leather"]:
		(weapon_mats[k] as ShaderMaterial).set_shader_parameter("wear", w)
	if _weapon_node != null:
		for m: ShaderMaterial in _weapon_node.get_meta("se_mats", []):
			m.set_shader_parameter("wear", w)


## Materialien eines Modells (SeGear.model) blitzen mit auf.
func _adopt(n: Node3D) -> void:
	for m: ShaderMaterial in n.get_meta("se_mats", []):
		mats.append(m)


## Pose für diesen Augenblick. c: state, kind, k (0..1 Fortschritt im Zustand), speed (m/s), side (Seitenschritt −1..1),
## blocking, alive.
func animate(delta: float, c: Dictionary) -> void:
	var st := String(c["state"])
	var kind_a := String(c.get("kind", ""))
	var k := float(c.get("k", 0.0))
	var spd := float(c.get("speed", 0.0))
	_walk += delta * spd * 2.4
	var run := clampf(spd / 5.0, 0.0, 1.0)
	var p := {}
	# Grundhaltung: breitbeinig, Knie gebeugt, Waffe vorn, Schild links vor dem Körper
	p["hips"] = Vector3(0, 0, 0)
	p["spine"] = Vector3(6, -10, 0)
	p["chest"] = Vector3(4, -8, 0)
	p["neck"] = Vector3(-4, 10, 0)
	p["head"] = Vector3(-4, 6, 0)
	p["shoulderR"] = Vector3(35, 0, 18)
	p["elbowR"] = Vector3(70, 0, 0)
	p["handR"] = Vector3(10, 0, 0)
	p["shoulderL"] = Vector3(45, 0, -20)
	p["elbowL"] = Vector3(60, 0, 25)
	p["handL"] = Vector3(0, 0, 0)
	p["hipR"] = Vector3(18, 0, 8)
	p["kneeR"] = Vector3(-30, 0, 0)
	p["footR"] = Vector3(12, 0, -8)
	p["hipL"] = Vector3(-6, 0, -8)
	p["kneeL"] = Vector3(-20, 0, 0)
	p["footL"] = Vector3(26, 0, 8)
	var shield_pos := Vector3(-0.3, 0.02, -0.32)
	var shield_rot := Vector3(0, 25, 0)
	var hip_y := 0.96 + sin(float(c.get("t", 0.0)) * 2.2) * 0.008
	# Laufen
	if run > 0.05 and st in ["idle", "block", "windup", "recover"]:
		var s := sin(_walk)
		p["hipR"] = p["hipR"].lerp(Vector3(-s * 38, 0, 6), run)
		p["hipL"] = p["hipL"].lerp(Vector3(s * 38, 0, -6), run)
		p["kneeR"] = p["kneeR"].lerp(Vector3(-20 - maxf(0.0, s) * 55, 0, 0), run)
		p["kneeL"] = p["kneeL"].lerp(Vector3(-20 - maxf(0.0, -s) * 55, 0, 0), run)
		p["footR"] = p["footR"].lerp(Vector3(10 + s * 10, 0, 0), run)
		p["footL"] = p["footL"].lerp(Vector3(10 - s * 10, 0, 0), run)
		p["spine"] = p["spine"] + Vector3(8 * run, s * 6 * run, 0)
		hip_y = 0.95 + absf(cos(_walk)) * 0.05 * run
	var heavy := kind_a == "heavy"
	match st:
		"windup":
			if heavy:
				p["chest"] = Vector3(-14 * k, -10, 0)
				p["shoulderR"] = Vector3(35 + 150 * k, 0, 20)
				p["elbowR"] = Vector3(70 + 40 * k, 0, 0)
				p["hipR"] = Vector3(25, 0, 8)
				hip_y = 0.96 - 0.06 * k
			elif kind_a == "bash":
				shield_pos = Vector3(-0.15, 0.02, -0.25 + 0.08 * k)
			else:
				p["chest"] = Vector3(4, -8 - 40 * k, 0)
				p["spine"] = Vector3(6, -10 - 15 * k, 0)
				p["shoulderR"] = Vector3(25, 0, 18 + 70 * k)
				p["elbowR"] = Vector3(70 - 20 * k, 0, 0)
		"active":
			if heavy:
				p["chest"] = Vector3(26, -6, 0)
				p["spine"] = Vector3(14, -6, 0)
				p["shoulderR"] = Vector3(70, 0, 10)
				p["elbowR"] = Vector3(10, 0, 0)
				p["hipR"] = Vector3(40, 0, 8)
				p["kneeR"] = Vector3(-55, 0, 0)
				hip_y = 0.86
			elif kind_a == "bash":
				shield_pos = Vector3(-0.05, 0.05, -0.55)
				shield_rot = Vector3(0, 0, 0)
				p["chest"] = Vector3(10, 20, 0)
			else:
				p["chest"] = Vector3(10, 38, 0)
				p["spine"] = Vector3(8, 14, 0)
				p["shoulderR"] = Vector3(85, 0, -20)
				p["elbowR"] = Vector3(15, 0, 0)
		"recover":
			var back := 1.0 - k
			p["chest"] = p["chest"].lerp(Vector3(10, 30, 0) if not heavy else Vector3(20, -6, 0), back * 0.8)
			p["shoulderR"] = p["shoulderR"].lerp(Vector3(80, 0, -10), back * 0.8)
		"block":
			shield_pos = Vector3(-0.08, 0.12, -0.42)
			shield_rot = Vector3(0, 5, 0)
			p["shoulderL"] = Vector3(80, 0, 15)
			p["elbowL"] = Vector3(40, 0, 60)
			p["chest"] = Vector3(12, 6, 0)
			p["shoulderR"] = Vector3(30, 0, 30)
			p["elbowR"] = Vector3(95, 0, 0)
			p["kneeR"] = Vector3(-40, 0, 0)
			p["kneeL"] = Vector3(-35, 0, 0)
			hip_y = 0.9
		"jump":
			var lift := sin(k * PI)
			p["hipR"] = Vector3(20 + 48 * lift, 0, 12)
			p["kneeR"] = Vector3(-30 - 57 * lift, 0, 0)
			p["kneeL"] = Vector3(-20 - 39 * lift, 0, 0)
			p["spine"] = Vector3(6 + 12 * lift, -10, 0)
		"dodge":
			p["spine"] = Vector3(30, 0, 0)
			p["chest"] = Vector3(25, 0, 0)
			p["hipR"] = Vector3(60, 0, 10)
			p["kneeR"] = Vector3(-90, 0, 0)
			p["hipL"] = Vector3(-20, 0, -10)
			p["kneeL"] = Vector3(-60, 0, 0)
			hip_y = 0.7
		"stagger":
			p["spine"] = Vector3(-18, 10, 0)
			p["chest"] = Vector3(-16, 12, 8)
			p["head"] = Vector3(-20, 0, 10)
			p["shoulderR"] = Vector3(20, 0, 60)
			p["shoulderL"] = Vector3(20, 0, -55)
			p["elbowR"] = Vector3(30, 0, 0)
			p["kneeR"] = Vector3(-45, 0, 0)
			shield_pos = Vector3(-0.5, -0.1, -0.15)
			shield_rot = Vector3(0, 70, 0)
		"grab":
			# linke Hand am Nacken des Gegners, rechte Waffe zurückgezogen
			p["chest"] = Vector3(14, -6, 0)
			p["shoulderL"] = Vector3(85, 0, 5)
			p["elbowL"] = Vector3(20, 0, 10)
			p["shoulderR"] = Vector3(40, 0, 40)
			p["elbowR"] = Vector3(100, 0, 0)
			p["kneeR"] = Vector3(-35, 0, 0)
			p["kneeL"] = Vector3(-30, 0, 0)
			hip_y = 0.9
		"held":
			# vornübergebeugt, Arme hängen, auf den Knien
			p["spine"] = Vector3(30, 0, 0)
			p["chest"] = Vector3(20, 0, 0)
			p["head"] = Vector3(25, 0, 0)
			p["shoulderR"] = Vector3(10, 0, 20)
			p["shoulderL"] = Vector3(10, 0, -20)
			p["hipR"] = Vector3(70, 0, 8)
			p["kneeR"] = Vector3(-90, 0, 0)
			p["hipL"] = Vector3(70, 0, -8)
			p["kneeL"] = Vector3(-90, 0, 0)
			shield_pos = Vector3(-0.5, -0.2, 0.0)
			hip_y = 0.6
		"dead":
			p["spine"] = Vector3(-10, 0, 0)
			p["head"] = Vector3(-30, 20, 0)
			p["shoulderR"] = Vector3(-10, 0, 80)
			p["shoulderL"] = Vector3(-10, 0, -80)
			p["elbowR"] = Vector3(10, 0, 0)
			p["elbowL"] = Vector3(10, 0, 0)
			p["hipR"] = Vector3(10, 0, 15)
			p["hipL"] = Vector3(5, 0, -15)
			p["kneeR"] = Vector3(-10, 0, 0)
			p["kneeL"] = Vector3(-25, 0, 0)
			shield_pos = Vector3(-0.6, -0.2, 0.0)
			shield_rot = Vector3(0, 90, 30)
	# Wurf und Anfeuern
	if st == "recover" and kind_a == "throw":
		p["shoulderR"] = Vector3(150, 0, 12).lerp(Vector3(55, 0, -5), clampf(k * 2.0, 0.0, 1.0))
		p["elbowR"] = Vector3(10, 0, 0)
		p["chest"] = Vector3(22, 25, 0)
		p["spine"] = Vector3(12, 10, 0)
	elif st == "recover" and kind_a == "appeal":
		p["shoulderR"] = Vector3(165, 0, 35)
		p["shoulderL"] = Vector3(165, 0, -35)
		p["elbowR"] = Vector3(25, 0, 0)
		p["elbowL"] = Vector3(25, 0, 0)
		p["chest"] = Vector3(-14, 0, 0)
		p["head"] = Vector3(-20, 0, 0)
		shield_pos = Vector3(-0.45, 0.35, -0.1)
		shield_rot = Vector3(-60, 60, 0)
	# Ohne (brauchbaren) rechten Arm schlägt der linke (gespiegelt); ohne Bein kniet er auf dem Stumpf.
	if not _right_ok() and _left_ok() and _weapon_id != "fists":
		for pair: Array in [["shoulderR", "shoulderL"], ["elbowR", "elbowL"], ["handR", "handL"]]:
			var v: Vector3 = p[pair[0]]
			p[pair[1]] = Vector3(v.x, -v.y, -v.z)
	var legs := int(missing.has("legR")) + int(missing.has("legL"))
	if legs > 0 and st != "dead":
		hip_y -= 0.34
		for side: String in ["R", "L"]:
			if not missing.has("leg" + side):
				p["hip" + side] = Vector3(75, 0, 6 if side == "R" else -6)
				p["knee" + side] = Vector3(-115, 0, 0)
				p["foot" + side] = Vector3(40, 0, 0)
		p["spine"] = p["spine"] + Vector3(10, 0, 0)
	# Gebrochene Glieder hängen schlaff bzw. knicken weg; gebrochenes Bein = Hinken
	for side: String in ["R", "L"]:
		var sx := 1.0 if side == "R" else -1.0
		if broken.has("arm" + side) and not missing.has("arm" + side):
			p["shoulder" + side] = Vector3(-4, 0, 10 * sx)
			p["elbow" + side] = Vector3(-28, 0, -18 * sx)
			p["hand" + side] = Vector3(-30, 0, 0)
		if broken.has("leg" + side) and not missing.has("leg" + side) and st != "dead":
			p["knee" + side] = Vector3(-8, 0, 28 * sx)
			p["foot" + side] = Vector3(-20, 0, 25 * sx)
			hip_y -= 0.05 + absf(sin(_walk)) * 0.06
	# Schnell in Schlägen, weich sonst
	var rate := 40.0 if st == "active" else (14.0 if st in ["windup", "dodge", "stagger"] else 9.0)
	var w := clampf(rate * delta, 0.0, 1.0)
	for n: String in p:
		var node: Node3D = j[n]
		node.rotation_degrees = Vector3(
			lerp_angle(deg_to_rad(node.rotation_degrees.x), deg_to_rad(p[n].x), w),
			lerp_angle(deg_to_rad(node.rotation_degrees.y), deg_to_rad(p[n].y), w),
			lerp_angle(deg_to_rad(node.rotation_degrees.z), deg_to_rad(p[n].z), w)) * (180.0 / PI)
	var hips: Node3D = j["hips"]
	hips.position.y = lerpf(hips.position.y, hip_y, w)
	_shield_node.position = _shield_node.position.lerp(shield_pos, w)
	_shield_node.rotation_degrees = _shield_node.rotation_degrees.lerp(shield_rot, w)


## Spitze der Waffe in Weltkoordinaten (für Schwung-Spuren).
func weapon_tip() -> Vector3:
	var g: Node3D = j["grip"]
	var len := 0.72 if _weapon_id == "sword" else (0.95 if _weapon_id == "club" else (0.7 if _weapon_id == "limb" else 0.1))
	return g.global_transform * Vector3(0, -len, 0)


func weapon_base() -> Vector3:
	return (j["grip"] as Node3D).global_position


const CUT_JOINT := {"head": "head", "armR": "shoulderR", "armL": "shoulderL", "legR": "hipR", "legL": "hipL"}


## Körperteil abtrennen: Teilbaum vom Körper lösen (Rückgabe, mit globaler Lage, noch ohne Eltern), am Körper bleibt ein
## Stumpf. Animation schreibt danach in Platzhalter, die Hand für die Waffe wechselt nach links.
func detach(part: String) -> Node3D:
	if not CUT_JOINT.has(part) or missing.has(part):
		return null
	missing.append(part)
	var node: Node3D = j[CUT_JOINT[part]]
	var parent := node.get_parent() as Node3D
	var xf := node.global_transform if node.is_inside_tree() else node.transform
	var at := node.position
	if _weapon_node != null and _weapon_node.get_parent() != null and node.is_ancestor_of(_weapon_node):
		_weapon_node.queue_free()
		_weapon_node = null
		_weapon_id = ""
	parent.remove_child(node)
	node.transform = xf
	for name: String in j.keys():
		var n: Node3D = j[name]
		if n == node or node.is_ancestor_of(n):
			j[name] = Node3D.new()  # Platzhalter (nicht im Baum)
	_update_grip()
	if part == "armL":
		_shield_node.visible = false
	# Stumpf: dunkles Fleisch mit hellem Knochen
	var dir := Vector3.UP if part == "head" else (Vector3.DOWN if part.begins_with("leg") else Vector3(signf(at.x), 0, 0))
	var stump := Node3D.new()
	parent.add_child(stump)
	stump.position = at
	if dir != Vector3.UP and dir != Vector3.DOWN:
		stump.rotation_degrees.z = -90.0 * dir.x
	elif dir == Vector3.DOWN:
		stump.rotation_degrees.x = 180.0
	var r := 0.075 if part == "head" else (0.1 if part.begins_with("leg") else 0.085)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r, -0.04), Vector2(r * 1.08, 0.0), Vector2(r * 0.8, 0.03), Vector2(0.0, 0.035)]), 12), _stump_mat, stump)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.07), Vector2(r * 0.3, 0.06), Vector2(r * 0.28, 0.0), Vector2(0.0, 0.0)]), 8), _bone_mat, stump)
	# Schnittfläche am abgetrennten Teil
	var cap := Node3D.new()
	node.add_child(cap)
	cap.rotation_degrees = stump.rotation_degrees + Vector3(180, 0, 0)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r, -0.03), Vector2(r * 1.05, 0.0), Vector2(r * 0.8, 0.02), Vector2(0.0, 0.025)]), 12), _stump_mat, cap)
	return node


func _right_ok() -> bool:
	return not missing.has("armR") and not broken.has("armR")


func _left_ok() -> bool:
	return not missing.has("armL") and not broken.has("armL")


## Waffe in die brauchbare Hand (rechts bevorzugt).
func _update_grip() -> void:
	var g := _grip_r if _right_ok() else _grip_l
	if j["grip"] == g:
		return
	j["grip"] = g
	if _weapon_node != null:
		_weapon_node.get_parent().remove_child(_weapon_node)
		g.add_child(_weapon_node)


## Gebrochene Teile übernehmen (Pose), Kopf zertrümmert: eingedrückt, Helm weg.
func set_broken(list: Array[String]) -> void:
	for part in list:
		if broken.has(part):
			continue
		broken.append(part)
		if part == "head" and j["head"] is Node3D and (j["head"] as Node3D).is_inside_tree():
			var h: Node3D = j["head"]
			h.scale = Vector3(1.3, 0.5, 1.25)
			h.position.y -= 0.06
			break_helmet()
			var cap := SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.12), Vector2(0.16, 0.08), Vector2(0.17, 0.0), Vector2(0.0, -0.02)]), 12), _stump_mat, h)
			cap.position.y = 0.04
	_update_grip()


func break_helmet() -> void:
	if _helm != null and _helm.visible:
		_helm.visible = false
