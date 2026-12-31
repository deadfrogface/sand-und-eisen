class_name SeRig
extends SeBody
## Gladiator aus der Mixamo-GLB (assets/characters/gladiator.glb, gebaut mit tools/blender/mixamo_pack.py):
## Skelett mit Mocap-Animationen statt Drehkörper-Puppe. Gleiche Schnittstelle wie SeBody, damit Kämpfer, Verletzungen
## und Effekte unverändert bleiben. Fehlt die Datei (z. B. CI ohne LFS), nimmt der Kämpfer SeBody.
## Angriffe laufen nicht frei, sondern werden über den Fortschritt im Zustand gespult: Treffer-Bild = Spielregel.

signal step_contact

## Erster Bodenkontakt je Schrittzyklus, zweiter Kontakt nach einer halben Periode.
const CONTACT := {"run": 0.28, "walk": 0.25, "walk_back": 0.34, "strafe_l": 0.07, "strafe_r": 0.42}
const PACE := 1.35  # Schlagclips laufen so viel schneller als aufgenommen
const SCENE := "res://assets/characters/gladiator.glb"
const CLIPS := "res://assets/characters/clips.json"

## Teil → Knochen, an dem geschnitten wird, und Endknochen (Richtung des Glieds)
const CUT := {
	"head": ["Head", "HeadTop_End"], "armR": ["RightArm", "RightHand"], "armL": ["LeftArm", "LeftHand"],
	"legR": ["RightUpLeg", "RightFoot"], "legL": ["LeftUpLeg", "LeftFoot"],
}

static var _scene: PackedScene
static var _clips: Dictionary = {}
static var _checked := false

var _model: Node3D
var _skel: Skeleton3D
var _player: AnimationPlayer
var _parts: Dictionary = {}  # Teil → MeshInstance3D
var _clip := ""
var _guard: Dictionary[int, Quaternion] = {}
var _guard_weight := 0.0
var _guard_hips := Quaternion.IDENTITY
var _spine := -1
var _hips := -1
var _stride := 0.0
var _sole_offset := 0.0
var _last_state := ""
var _att: Dictionary = {}  # Knochen → BoneAttachment3D
var _unit := 1.0  # Maßstab Skelett → Meter (Mixamo: cm)


## Ist das Modell da (LFS geholt, importiert)?
static func available() -> bool:
	if not _checked:
		_checked = true
		if ResourceLoader.exists(SCENE):
			_scene = load(SCENE) as PackedScene
		if FileAccess.file_exists(CLIPS):
			_clips = JSON.parse_string(FileAccess.get_file_as_string(CLIPS))
	return _scene != null and not _clips.is_empty()


func _init() -> void:
	tilt_on_death = false


func build(p_kind: String, p_cloth: Color, p_skin: Color) -> void:
	kind = p_kind
	cloth = p_cloth
	skin = p_skin
	var k: Dictionary = KINDS[kind]
	var m_metal := _m(k["metal"], 0.85)
	var m_crest := _m(k["crest"], 0.0)
	var m_ink := _m(SeLook.INK, 0.0, 0.0)
	var m_linen := _m(SeLook.LINEN, 0.0)
	var m_leather := _m(SeLook.LEATHER, 0.1)
	weapon_mats = {"metal": _m(SeLook.IRON, 0.9), "wood": _m(SeLook.WOOD, 0.0), "leather": m_leather, "paint": _m(cloth, 0.0)}
	var model := _scene.instantiate() as Node3D
	_model = model
	add_child(model)
	model.rotation_degrees.y = 180.0  # glTF schaut nach +Z, Kämpfer nach −Z
	var sc := float(_clips.get("scale", 1.0))
	model.scale = Vector3.ONE * sc
	_skel = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_unit = (_skel.get_parent() as Node3D).transform.basis.get_scale().x
	_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_strip_root_motion(_skel.get_parent() as Node3D)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.playback_default_blend_time = 0.12
	var loops: Array = _clips.get("loop", [])
	for n: StringName in _player.get_animation_list():
		_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR if loops.has(String(n)) else Animation.LOOP_NONE
	# Netze: PBR mit den Tripo-Karten (Farbe, Normale, Rauheit)
	for mi: MeshInstance3D in _meshes(model):
		var part := String(mi.name).trim_prefix("part_")
		_parts[part] = mi
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var m := _m(skin, 0.0)
			if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
				var bm := src as BaseMaterial3D
				# Hautton je Kämpfer: Textur relativ zur Grundhaut einfärben (Gegner sehen nicht gleich aus)
				var t := Vector3(skin.r / SeLook.SKIN.r, skin.g / SeLook.SKIN.g, skin.b / SeLook.SKIN.b)
				m.set_shader_parameter("albedo", Vector3(1.0, 0.97, 0.94) * t.lerp(Vector3.ONE, 0.25))
				if kind != "galea" or cloth != SeLook.BLOOD_RED:
					m.set_shader_parameter("cloth_tint", Vector3(cloth.r, cloth.g, cloth.b))
				m.set_shader_parameter("use_tex", true)
				m.set_shader_parameter("albedo_tex", bm.albedo_texture)
				if bm.normal_enabled and bm.normal_texture != null:
					m.set_shader_parameter("use_nrm", true)
					m.set_shader_parameter("normal_tex", bm.normal_texture)
				if bm.roughness_texture != null:
					m.set_shader_parameter("use_rough", true)
					m.set_shader_parameter("rough_tex", bm.roughness_texture)
			mi.set_surface_override_material(s, m)
	# Ausrüstung an den Knochen (Maße aus clips.json → gear, im Modellmaßstab)
	var gear: Dictionary = _clips.get("gear", {})
	# Lendenschurz (subligaculum) und breiter Gürtel (balteus), wie bei SeBody – nur wenn die Figur keine eigene Kleidung hat
	var m_cloth := _m(cloth, 0.0)
	var loin := Node3D.new()
	if bool(_clips.get("clothes", false)):
		loin.visible = false
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.17, 0.08), Vector2(0.2, 0.0), Vector2(0.23, -0.12), Vector2(0.25, -0.22), Vector2(0.0, -0.22)]), 20, 1.2, 0.9), m_cloth, loin)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.175, 0.15), Vector2(0.19, 0.13), Vector2(0.195, 0.04), Vector2(0.18, 0.02)]), 24, 1.2, 0.95, 1.0, false), m_metal, loin)
	SeMesh.inst(SeMesh.tube([Vector3(0, 0.04, -0.19), Vector3(0, -0.15, -0.23), Vector3(0, -0.34, -0.21)] as Array[Vector3], [0.08, 0.09, 0.08] as Array[float], 10, 0.2, Vector3.FORWARD), m_cloth, loin)
	_attach("Hips", loin, gear.get("hips", {}))
	var helm := SeGear.helmet(kind, m_metal, m_crest, m_ink)
	_adopt(helm)
	_helm = helm
	_attach("Head", helm, gear.get("helm_" + kind, gear.get("helm", {})))
	if bool(k["manica"]):
		var manica := Node3D.new()
		for i in 5:
			var r := 0.06 - i * 0.003
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r - 0.005, 0.025), Vector2(r + 0.01, 0.018), Vector2(r + 0.01, -0.018), Vector2(r - 0.005, -0.025)]), 14, 1.0, 1.0, 1.0, false),
				m_metal if kind != "secutor" else m_linen, manica, Vector3(0, 0.04 + i * 0.045, 0))
		_attach("RightForeArm", manica, gear.get("manica", {}))
	var greave := String(k["greave"])
	for side: String in ["Left", "Right"]:
		if greave == "both" or (greave == "left" and side == "Left"):
			var g := Node3D.new()
			# Der Wadenmuskel liegt im Tripo-Netz seitlich vom Mixamo-Knochen.
			# Die beiden Beinschienen sitzen deshalb spiegelbildlich versetzt.
			var shell := SeMesh.p([Vector2(0.069, 0.37), Vector2(0.085, 0.32), Vector2(0.093, 0.22),
				Vector2(0.084, 0.13), Vector2(0.08, 0.055), Vector2(0.088, 0.026)])
			SeMesh.inst(SeMesh.lathe(shell, 20, 1.0, 1.23), m_metal, g)
			for band: Vector2 in [Vector2(0.085, 0.073), Vector2(0.09, 0.31)]:
				var profile := SeMesh.p([band + Vector2(0, 0.016), band + Vector2(0.002, 0), band - Vector2(0, 0.016)])
				SeMesh.inst(SeMesh.lathe(profile, 20, 1.0, 1.23), weapon_mats["leather"], g)
			_attach(side + "Leg", g, gear.get("greave_" + side, {}))
	_shield_node = Node3D.new()
	var s := SeGear.shield(weapon_mats["wood"], m_metal, weapon_mats["paint"], kind)
	_adopt(s)
	if kind == "galea" and cloth != SeLook.BLOOD_RED:  # zweiter Spieler: auch der Schild in seiner Farbe
		for m: ShaderMaterial in s.get_meta("se_mats", []):
			m.set_shader_parameter("cloth_tint", Vector3(cloth.r, cloth.g, cloth.b))
	_shield_node.add_child(s)
	_attach("LeftForeArm", _shield_node, gear.get("shield", {}))
	_grip_r = Node3D.new()
	_attach("RightHand", _grip_r, gear.get("gripR", {}))
	_grip_l = Node3D.new()
	_attach("LeftHand", _grip_l, gear.get("gripL", {}))
	j["grip"] = _grip_r
	_stump_mat = _m(Color("5a0f0b"), 0.0, 1.6)
	_bone_mat = _m(Color("e8dcc0"), 0.0, 1.2)
	_cache_guard()
	_play("idle", 0.0)


func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_meshes(c))
	return out


## Teil an einen Knochen hängen; o = {"pos": [x,y,z], "rot": [x,y,z], "scale": s}
func _attach(bone: String, node: Node3D, o: Dictionary) -> void:
	if not _att.has(bone):
		var a := BoneAttachment3D.new()
		a.bone_name = bone
		_skel.add_child(a)
		_att[bone] = a
	var a3: BoneAttachment3D = _att[bone]
	a3.add_child(node)
	var p: Array = o.get("pos", [0, 0, 0])
	var r: Array = o.get("rot", [0, 0, 0])
	node.position = Vector3(p[0], p[1], p[2]) / _unit
	node.rotation_degrees = Vector3(r[0], r[1], r[2])
	node.scale = Vector3.ONE * float(o.get("scale", 1.0)) / _unit


## Schleifen-Clips laufen auf der Stelle: waagrechtes Wandern der Hüfte herausrechnen (Wippen bleibt).
## „inplace“-Clips (Schläge, Treffer) bleiben ebenfalls stehen. Einmal je Clip (die Animationen sind zwischen allen Kämpfern geteilt).
func _strip_root_motion(holder: Node3D) -> void:
	var up := holder.transform.basis.inverse() * Vector3.UP
	up = up.normalized()
	var path := NodePath(String(holder.name) + "/Skeleton3D:Hips")
	for n: StringName in _player.get_animation_list():
		var an := _player.get_animation(n)
		var stay := (_clips.get("inplace", []) as Array).has(String(n))
		if an.has_meta("se_inplace") or not (stay or (_clips.get("loop", []) as Array).has(String(n))):
			continue
		an.set_meta("se_inplace", true)
		var t := an.find_track(path, Animation.TYPE_POSITION_3D)
		var cnt := an.track_get_key_count(t) if t >= 0 else 0
		if cnt < 2:
			continue
		var a: Vector3 = an.track_get_key_value(t, 0)
		var b: Vector3 = an.track_get_key_value(t, cnt - 1)
		var drift := (b - a) - up * (b - a).dot(up)
		for i in cnt:
			var v: Vector3 = an.track_get_key_value(t, i)
			var f := an.track_get_key_time(t, i) / maxf(an.length, 0.001)
			if stay:
				# Schläge: den Weg nach vorn macht das Spiel (Ausfallschritt), nur ein Rest Gewichtsverlagerung bleibt
				var off := (v - a) - up * (v - a).dot(up)
				var rise := maxf(0.0, (v - a).dot(up)) * (1.0 - float((_clips.get("lift", {}) as Dictionary).get(String(n), 1.0)))
				an.track_set_key_value(t, i, v - off * 0.82 - up * rise)
			else:
				an.track_set_key_value(t, i, v - drift * f)


func _play(clip: String, blend: float = -1.0) -> void:
	if clip == _clip or not _player.has_animation(clip):
		return
	_clip = clip
	_player.play(clip, blend)


## Der Block-Clip hat eine feste Schutzhaltung. Beim Gehen nur den Oberkörper
## übernehmen, damit das Becken und beide Beine ihren Schritt fortsetzen.
func _cache_guard() -> void:
	var pose := _player.get_animation("block")
	_spine = _skel.find_bone("Spine")
	_hips = _skel.find_bone("Hips")
	for track in pose.get_track_count():
		if pose.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path := pose.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone := _skel.find_bone(path.get_subname(0))
		if bone == _hips:
			_guard_hips = pose.rotation_track_interpolate(track, 0.0)
		var at := bone
		while at >= 0 and at != _spine:
			at = _skel.get_bone_parent(at)
		if at >= 0:
			_guard[bone] = pose.rotation_track_interpolate(track, 0.0)


func _gait(speed: float, side: float, forward: float) -> String:
	if speed < 0.18:
		return "idle"
	if absf(side) > absf(forward):
		return "strafe_r" if side > 0.0 else "strafe_l"
	if forward < 0.0:
		return "walk_back"
	return "run" if speed > (2.65 if _clip == "run" else 3.2) else "walk"


## Clip für einen Schlag: leichte Schläge wechseln je nach Stand der Folge, Champions springen beim schweren.
func _strike(map: Dictionary, kind_a: String, c: Dictionary) -> Dictionary:
	if kind_a == "heavy" and bool(c.get("leap", false)) and map.has("leap"):
		return map["leap"]
	var combo := int(c.get("combo", 0))
	if kind_a == "light" and combo > 0 and map.has("light%d" % (combo + 1)):
		return map["light%d" % (combo + 1)]
	return map[kind_a]


## Die Animation folgt dem Fortschritt der Kampfphase (0 = Start, 1 = Ende).
func animate(delta: float, c: Dictionary) -> void:
	var st := String(c["state"])
	var kind_a := String(c.get("kind", ""))
	var k := float(c.get("k", 0.0))
	var spd := float(c.get("speed", 0.0))
	var side := float(c.get("side", 0.0))
	var forward := float(c.get("forward", spd if is_zero_approx(side) else 0.0))
	var map: Dictionary = _clips["map"]
	var clip := "idle"
	var scrub := -1.0
	var rate := 1.0
	var drive := 0.0
	var lean := Vector3.ZERO
	var dip := 0.0
	var moving := false
	match st:
		"windup", "active", "recover":
			if kind_a == "bash":
				# Der alte „bash“-Clip schwingt das Schwert. Stoß aus der Deckung,
				# Gewichtsverlagerung nach vorne, dann in den Stand zurück.
				clip = "block"
				drive = smoothstep(0.35, 1.0, k) if st == "windup" else (1.0 if st == "active" else 1.0 - smoothstep(0.0, 0.8, k))
				lean.x = -0.17 * drive
			elif kind_a in ["throw", "appeal"]:
				clip = map[kind_a]["clip"]
				scrub = k
			elif map.has(kind_a):
				var e := _strike(map, kind_a, c)
				clip = e["clip"]
				var a := float(e["hit"][0])
				var b := float(e["hit"][1])
				# Nur den Ausschnitt um den Treffer zeigen, nahe am Originaltempo: ein ganzer Clip in 0,5 s wirkt gehetzt
				var span := float(c.get("dur", INF)) * PACE / _player.get_animation(clip).length
				if st == "windup":
					scrub = lerpf(maxf(0.0, a - span), a, k)
				elif st == "active":
					scrub = lerpf(a, b, k)
				else:
					scrub = lerpf(b, minf(1.0, b + span), k)
		"jump":
			# Ein aufgezogener Laufschritt. Das Knie bleibt am Scheitel kurz oben.
			clip = "run"
			scrub = lerpf(0.16, 0.42, 0.5 - 0.5 * cos(k * PI))
			lean.x = -0.07 * sin(k * PI)
		"dodge":
			clip = "dodge"
			scrub = k
			var weight := sin(k * PI) / maxf(spd, 0.01)
			lean = Vector3(-forward * weight * 0.26, 0, -side * weight * 0.33)
			dip = 0.06 * sin(k * PI)
		"stagger":
			clip = "hit_big" if bool(c.get("big", false)) else "hit"
			scrub = k
		"grab":
			clip = "grab"
		"held":
			clip = "held"
		"dead":
			clip = "death" if get_instance_id() % 2 == 0 else "death2"
			rate = 1.25 if clip == "death2" else 1.0
		_:
			if missing.has("legR") or missing.has("legL"):
				clip = "held"
			else:
				clip = _gait(spd, side, forward)
				moving = clip != "idle"
				if moving:
					rate = spd / float(_clips["run_speed"] if clip == "run" else _clips["walk_speed"])
				elif st == "block":
					clip = "block"
				elif bool(c.get("cheer", false)):
					clip = "cheer"
			var landing := float(c.get("landing", 0.0))
			dip = 0.085 * sin(landing * PI)
			lean.x = -dip
	# Nur das Modell neigen, nie das Kampfsystem oder die Kamera.
	rotation = lean
	position.z = -0.17 * drive
	# Im Stand liegen die Sohlen des Tripo-Netzes rund drei Zentimeter
	# über dem Sand. Beim Gehen stimmt der Kontakt schon ohne Korrektur.
	var soles: Dictionary = _clips.get("sole_offset", {})
	_sole_offset = move_toward(_sole_offset, float(soles.get(clip, 0.0)), delta * 0.38)
	_model.position.y = -dip - _sole_offset
	if not _player.has_animation(clip):
		clip = "idle"
		scrub = -1.0
	var changed := clip != _clip
	_play(clip, 0.06 if scrub >= 0.0 or st == "block" else -1.0)
	if scrub >= 0.0:
		var target := clampf(scrub, 0.0, 1.0) * _player.current_animation_length
		if changed or target < _player.current_animation_position or (st == "stagger" and _last_state != st):
			# knapp vor das Ziel springen, damit die Überblendung aus der alten Pose weiterläuft
			_player.seek(maxf(0.0, target - delta), false)
		_player.advance(maxf(0.0, target - _player.current_animation_position))
	else:
		if moving and changed:
			_player.seek(_stride * _player.current_animation_length, false)
		_player.advance(delta * clampf(rate, 0.4, 2.2))
		if moving:
			var previous := _stride
			_stride = fposmod(_player.current_animation_position / _player.current_animation_length, 1.0)
			var mark := float(CONTACT[clip])
			if fposmod(_stride - mark, 0.5) < fposmod(previous - mark, 0.5):
				step_contact.emit()
	_last_state = st
	_guard_weight = move_toward(_guard_weight, 1.0 if st == "block" else 0.0, delta * 16.0)
	if _guard_weight > 0.0:
		# Die Hüfte dreht sich beim Rückwärtsgehen um rund 75°. Den Oberkörper
		# in der Schutzhaltung halten, unabhängig von der aktuellen Beckenrotation.
		var untwist := _skel.get_bone_pose_rotation(_hips).inverse() * _guard_hips
		for bone: int in _guard:
			var target := untwist * _guard[bone] if bone == _spine else _guard[bone]
			_skel.set_bone_pose_rotation(bone, _skel.get_bone_pose_rotation(bone).slerp(target, _guard_weight))
	_overrides()


## Nach der Animation: abgetrennte Glieder klein, gebrochene schlaff, zertrümmerter Kopf platt.
func _overrides() -> void:
	for part: String in missing:
		var i := _skel.find_bone(CUT[part][0])
		if i >= 0:
			_skel.set_bone_pose_scale(i, Vector3.ONE * 0.001)
	for part: String in broken:
		if missing.has(part):
			continue
		match part:
			"armR", "armL":
				var fa := _skel.find_bone(("Right" if part == "armR" else "Left") + "ForeArm")
				if fa >= 0:
					_skel.set_bone_pose_rotation(fa, _skel.get_bone_pose_rotation(fa) * Quaternion(Vector3.FORWARD, deg_to_rad(-35.0 if part == "armR" else 35.0)))
			"legR", "legL":
				var lg := _skel.find_bone(("Right" if part == "legR" else "Left") + "Leg")
				if lg >= 0:
					_skel.set_bone_pose_rotation(lg, _skel.get_bone_pose_rotation(lg) * Quaternion(Vector3.FORWARD, deg_to_rad(25.0)))
			"head":
				var h := _skel.find_bone("Head")
				if h >= 0:
					_skel.set_bone_pose_scale(h, Vector3(1.3, 0.55, 1.25))


func set_flash(v: float) -> void:
	for m in mats:
		m.set_shader_parameter("flash", v)


func weapon_tip() -> Vector3:
	var g: Node3D = j["grip"]
	var len := 0.72 if _weapon_id == "sword" else (0.95 if _weapon_id == "club" else (0.7 if _weapon_id == "limb" else 0.1))
	return g.global_transform * Vector3(0, -len, 0)


## Glied abtrennen: Netz am Körper ausblenden, Knochen schrumpfen; zurück kommt ein eigenes Skelett in der aktuellen Pose
## mit nur diesem Teil, so ausgerichtet wie bei SeBody (Schnitt im Ursprung, Glied nach −Y, Kopf nach +Y).
func detach(part: String) -> Node3D:
	if not CUT.has(part) or missing.has(part):
		return null
	missing.append(part)
	var cut := _skel.find_bone(CUT[part][0])
	var tip := _skel.find_bone(CUT[part][1])
	if part.ends_with("R") and _weapon_node != null and part.begins_with("arm") and j["grip"] == _grip_r:
		_weapon_node.queue_free()
		_weapon_node = null
		_weapon_id = ""
	if part == "armL":
		_shield_node.visible = false
	var piece := Node3D.new()
	var sk := Skeleton3D.new()
	piece.add_child(sk)
	for i in _skel.get_bone_count():
		sk.add_bone(_skel.get_bone_name(i))
	for i in _skel.get_bone_count():
		sk.set_bone_parent(i, _skel.get_bone_parent(i))
		sk.set_bone_rest(i, _skel.get_bone_rest(i))
		sk.set_bone_pose_position(i, _skel.get_bone_pose_position(i))
		sk.set_bone_pose_rotation(i, _skel.get_bone_pose_rotation(i))
		sk.set_bone_pose_scale(i, _skel.get_bone_pose_scale(i))
	var src: MeshInstance3D = _parts.get(part)
	if src != null:
		var mi := MeshInstance3D.new()
		mi.mesh = src.mesh
		mi.skin = src.skin
		for s in src.mesh.get_surface_count():
			mi.set_surface_override_material(s, src.get_surface_override_material(s))
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
		src.visible = false
	if part == "head" and _helm != null and _helm.visible:
		var a := BoneAttachment3D.new()
		a.bone_name = "Head"
		sk.add_child(a)
		var h := _helm.duplicate() as Node3D
		a.add_child(h)
		_helm.visible = false
	# Schnitt in den Ursprung, Glied entlang −Y (Kopf +Y), in Welt-Ausrichtung und Metern
	var g := _skel.global_transform if _skel.is_inside_tree() else (_skel.get_parent() as Node3D).transform
	var p0 := g * _skel.get_bone_global_pose(cut).origin
	var p1 := g * _skel.get_bone_global_pose(tip).origin if tip >= 0 else p0 + Vector3.DOWN
	var dir := (p1 - p0).normalized()
	var q := Quaternion(dir, Vector3.UP if part == "head" else Vector3.DOWN)
	sk.transform = Transform3D(Basis(q), Vector3.ZERO) * Transform3D(g.basis, g.origin - p0)
	# Stumpf am Elternknochen
	var parent := _skel.get_bone_parent(cut)
	var stump := Node3D.new()
	var r := 0.06 if part == "head" else (0.075 if part.begins_with("leg") else 0.06)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r, -0.03), Vector2(r * 1.08, 0.0), Vector2(r * 0.8, 0.025), Vector2(0.0, 0.03)]), 12), _stump_mat, stump)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.055), Vector2(r * 0.3, 0.045), Vector2(r * 0.28, 0.0), Vector2(0.0, 0.0)]), 8), _bone_mat, stump)
	var rest := _skel.get_bone_rest(cut).origin
	_attach(_skel.get_bone_name(parent), stump, {"pos": [rest.x * _unit, rest.y * _unit, rest.z * _unit]})
	var cap := Node3D.new()
	piece.add_child(cap)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r, -0.03), Vector2(r * 1.05, 0.0), Vector2(r * 0.8, 0.02), Vector2(0.0, 0.025)]), 12), _stump_mat, cap)
	if part == "head":
		cap.rotation_degrees.x = 180.0
	_update_grip()
	_overrides()
	return piece


func set_broken(list: Array[String]) -> void:
	for part in list:
		if broken.has(part):
			continue
		broken.append(part)
		if part == "head":
			break_helmet()
	_update_grip()
