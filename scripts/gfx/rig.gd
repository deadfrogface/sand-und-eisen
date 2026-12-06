class_name SeRig
extends SeBody
## Gladiator aus der Mixamo-GLB (assets/characters/gladiator.glb, gebaut mit tools/blender/mixamo_pack.py):
## Skelett mit Mocap-Animationen statt Drehkörper-Puppe. Gleiche Schnittstelle wie SeBody, damit Kämpfer, Verletzungen
## und Effekte unverändert bleiben. Fehlt die Datei (z. B. CI ohne LFS), nimmt der Kämpfer SeBody.
## Angriffe laufen nicht frei, sondern werden über den Fortschritt im Zustand gespult: Treffer-Bild = Spielregel.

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

var _skel: Skeleton3D
var _player: AnimationPlayer
var _parts: Dictionary = {}  # Teil → MeshInstance3D
var _clip := ""
var _att: Dictionary = {}  # Knochen → BoneAttachment3D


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
	add_child(model)
	model.rotation_degrees.y = 180.0  # glTF schaut nach +Z, Kämpfer nach −Z
	var sc := float(_clips.get("scale", 1.0))
	model.scale = Vector3.ONE * sc
	_skel = model.find_child("Skeleton3D", true, false) as Skeleton3D
	_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.playback_default_blend_time = 0.12
	var loops: Array = _clips.get("loop", [])
	for n: StringName in _player.get_animation_list():
		_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR if loops.has(String(n)) else Animation.LOOP_NONE
	# Netze: Tusche-und-Bronze-Shader mit der Mixamo-Textur, Haut/Stoff leicht zur Palette gezogen
	for mi: MeshInstance3D in _meshes(model):
		var part := String(mi.name).trim_prefix("part_")
		_parts[part] = mi
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var m := _m(Color(1.0, 0.96, 0.9), 0.0)
			if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
				m.set_shader_parameter("use_tex", true)
				m.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
			elif src is BaseMaterial3D:
				var c := (src as BaseMaterial3D).albedo_color
				m.set_shader_parameter("albedo", Vector3(c.r, c.g, c.b))
			mi.set_surface_override_material(s, m)
	# Ausrüstung an den Knochen (Maße aus clips.json → gear, im Modellmaßstab)
	var gear: Dictionary = _clips.get("gear", {})
	var helm := SeGear.helmet(kind, m_metal, m_crest, m_ink)
	_helm = helm
	_attach("Head", helm, gear.get("helm", {}))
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
			SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.07, 0.4), Vector2(0.085, 0.36), Vector2(0.083, 0.22), Vector2(0.06, 0.04), Vector2(0.055, 0.0)]), 16, 1.0, 1.0, 1.3, false), m_metal, g)
			_attach(side + "Leg", g, gear.get("greave", {}))
	_shield_node = Node3D.new()
	var s := SeGear.shield(weapon_mats["wood"], m_metal, weapon_mats["paint"])
	_shield_node.add_child(s)
	_attach("LeftForeArm", _shield_node, gear.get("shield", {}))
	_grip_r = Node3D.new()
	_attach("RightHand", _grip_r, gear.get("gripR", {}))
	_grip_l = Node3D.new()
	_attach("LeftHand", _grip_l, gear.get("gripL", {}))
	j["grip"] = _grip_r
	_stump_mat = _m(Color("5a0f0b"), 0.0, 1.6)
	_bone_mat = _m(Color("e8dcc0"), 0.0, 1.2)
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
	node.position = Vector3(p[0], p[1], p[2])
	node.rotation_degrees = Vector3(r[0], r[1], r[2])
	node.scale = Vector3.ONE * float(o.get("scale", 1.0))


func _play(clip: String, blend: float = -1.0) -> void:
	if clip == _clip or not _player.has_animation(clip):
		return
	_clip = clip
	_player.play(clip, blend)


## Pose für diesen Augenblick: Zustand → Mixamo-Clip; Angriffe im Takt der Spielregel gespult.
func animate(delta: float, c: Dictionary) -> void:
	var st := String(c["state"])
	var ka := String(c.get("kind", ""))
	var k := float(c.get("k", 0.0))
	var spd := float(c.get("speed", 0.0))
	var side := float(c.get("side", 0.0))
	var map: Dictionary = _clips["map"]
	var legless := missing.has("legR") or missing.has("legL")
	var clip := "idle"
	var scrub := -1.0  # 0..1 im Clip, −1 = frei laufen
	var rate := 1.0
	match st:
		"windup", "active", "recover":
			var key := ka if map.has(ka) else "light"
			var e: Dictionary = map[key]
			clip = e["clip"]
			var a := float(e.get("hit", [0.35, 0.55])[0])
			var b := float(e.get("hit", [0.35, 0.55])[1])
			var q := 1.0 - k
			scrub = q * a if st == "windup" else (a + q * (b - a) if st == "active" else b + q * (1.0 - b))
		"block":
			clip = "block"
		"dodge":
			clip = "dodge"
			scrub = 1.0 - k
		"stagger":
			clip = "hit"
			scrub = 1.0 - k
		"grab":
			clip = "grab"
		"held":
			clip = "held"
		"dead":
			clip = "death"
		_:
			if legless:
				clip = "held"
			elif spd > 3.2:
				clip = "run"
				rate = spd / float(_clips.get("run_speed", 5.0))
			elif spd > 0.35:
				# im Lock-on seitlich gehen, sonst vorwärts
				clip = "strafe_r" if side > spd * 0.6 else ("strafe_l" if side < -spd * 0.6 else "walk")
				rate = spd / float(_clips.get("walk_speed", 1.6))
	if not _player.has_animation(clip):
		clip = "idle"
		scrub = -1.0
	_play(clip, 0.06 if scrub >= 0.0 else -1.0)
	if scrub >= 0.0:
		var target := clampf(scrub, 0.0, 1.0) * _player.current_animation_length
		var now := _player.current_animation_position
		if target >= now:
			_player.advance(target - now)
		else:
			_player.seek(target, false)
			_player.advance(0.0)
	else:
		_player.advance(delta * clampf(rate, 0.5, 1.8))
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
	# Schnitt in den Ursprung, Glied entlang −Y (Kopf +Y); Modellmaßstab mitnehmen
	var model := _skel.get_parent() as Node3D
	var sc := model.scale.x
	var p0 := _skel.get_bone_global_pose(cut).origin
	var p1 := _skel.get_bone_global_pose(tip).origin if tip >= 0 else p0 + Vector3.DOWN
	var dir := (p1 - p0).normalized()
	var q := Quaternion(dir, Vector3.UP if part == "head" else Vector3.DOWN)
	var b := Basis(q).scaled(Vector3.ONE * sc)
	sk.transform = Transform3D(b, -(b * p0))
	# Stumpf am Elternknochen
	var parent := _skel.get_bone_parent(cut)
	var stump := Node3D.new()
	var r := 0.06 if part == "head" else (0.075 if part.begins_with("leg") else 0.06)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r, -0.03), Vector2(r * 1.08, 0.0), Vector2(r * 0.8, 0.025), Vector2(0.0, 0.03)]), 12), _stump_mat, stump)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.055), Vector2(r * 0.3, 0.045), Vector2(r * 0.28, 0.0), Vector2(0.0, 0.0)]), 8), _bone_mat, stump)
	var rest := _skel.get_bone_rest(cut).origin
	_attach(_skel.get_bone_name(parent), stump, {"pos": [rest.x, rest.y, rest.z], "scale": 1.0 / sc})
	var cap := Node3D.new()
	sk.add_child(cap)
	SeMesh.inst(SeMesh.lathe(SeMesh.p([Vector2(r, -0.03), Vector2(r * 1.05, 0.0), Vector2(r * 0.8, 0.02), Vector2(0.0, 0.025)]), 12), _stump_mat, cap)
	cap.transform = Transform3D(Basis(Quaternion(Vector3.UP, -dir)).scaled(Vector3.ONE / sc), p0)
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
