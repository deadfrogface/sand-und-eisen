extends SeTestCase
## Mixamo-Figur (SeRig): Clips aus clips.json vorhanden, Laufen auf der Stelle, Abtrennen liefert ein eigenes Stück.


func _rig() -> SeRig:
	var b := SeRig.new()
	b.build("galea", SeLook.BLOOD_RED, SeLook.SKIN)
	return b


func test_clips_present() -> void:
	if not SeRig.available():
		check(true, "Modell fehlt (LFS) – SeBody springt ein")
		return
	var b := _rig()
	var ap := b.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for n: String in ["idle", "walk", "run", "block", "hit", "death", "slash", "slash2", "slash3", "slash_heavy", "leap", "hit_big", "death2", "cheer", "bash"]:
		check(ap.has_animation(n), "Clip %s vorhanden" % n)
	b.free()


func test_walk_in_place() -> void:
	if not SeRig.available():
		check(true, "Modell fehlt")
		return
	var b := _rig()
	var ap := b.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var an := ap.get_animation("walk")
	var t := an.find_track(NodePath("Gladiator/Skeleton3D:Hips"), Animation.TYPE_POSITION_3D)
	var a: Vector3 = an.track_get_key_value(t, 0)
	var e: Vector3 = an.track_get_key_value(t, an.track_get_key_count(t) - 1)
	check((e - a).length() * 0.01 < 0.05, "Gehen wandert nicht (%.2f m)" % ((e - a).length() * 0.01))
	b.free()


func test_detach_piece() -> void:
	if not SeRig.available():
		check(true, "Modell fehlt")
		return
	var b := _rig()
	b.animate(0.1, {"state": "idle", "speed": 0.0})
	var piece := b.detach("armR")
	check(piece != null, "Arm abgetrennt")
	check(b.missing.has("armR"), "Arm fehlt am Körper")
	check(b.detach("armR") == null, "zweimal geht nicht")
	var mi := piece.find_child("*", true, false)
	check(mi != null, "Stück hat Inhalt")
	piece.free()
	b.free()


## Ausrüstungs-Modelle (assets/gear): Lage wie SeGear (Waffe: Griff im Ursprung, Klinge nach −Y), Farbtextur geladen.
func test_gear_models() -> void:
	for name: String in ["sword", "club", "shield", "helmet"]:
		var n := SeGear.model(name)
		if n == null:
			check(true, "%s fehlt – Code-Form springt ein" % name)
			continue
		var box := AABB()
		var first := true
		for node: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var b := mi.transform * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var mats: Array = n.get_meta("se_mats", [])
		check(mats.size() > 0 and bool((mats[0] as ShaderMaterial).get_shader_parameter("use_tex")), "%s hat Farbtextur" % name)
		if name in ["sword", "club"]:
			check(box.position.y < -0.6 and box.end.y > 0.05 and box.end.y < 0.25, "%s: Griff oben, Klinge nach unten (%s)" % [name, box])
		elif name == "shield":
			check(absf(box.size.x - 0.86) < 0.05 and box.size.y < 0.4, "Schild flach um +Y (%s)" % box)
		n.free()


func test_melee_contact_pose_and_monotonic_time() -> void:
	if not SeRig.available():
		check(true, "Modell fehlt")
		return
	var b := _rig()
	tree.root.add_child(b)
	b.set_weapon("sword")
	b.set_shield(true)
	for hit: Array in [[SeCombat.LIGHT, 0, false], [SeCombat.LIGHT, 1, false], [SeCombat.LIGHT, 2, false], [SeCombat.HEAVY, 0, false], [SeCombat.HEAVY, 0, true]]:
		var kind := String(hit[0])
		var last := -1.0
		for state: String in ["windup", "active", "recover"]:
			for frame in 6:
				b.animate(1.0 / 60.0, {"state": state, "kind": kind, "k": frame / 6.0, "dur": 0.3, "combo": hit[1], "leap": hit[2]})
				var pos := b._player.current_animation_position
				check(pos >= last, "%s läuft vorwärts (%s)" % [kind, state])
				last = pos
				if state == "active" and frame == 0:
					var sk := b._skel
					var hand := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))
					var tip := hand * b._grip_r.transform * Vector3(0, -0.72, 0)
					check(absf(tip.x) < 0.75 and tip.z < -0.95 and tip.y > 0.6, "%s trifft vorn auf Körperhöhe, Spitze %s" % [hit, tip])
	b.free()


func test_directional_clips_and_guard() -> void:
	if not SeRig.available():
		check(true, "Modell fehlt")
		return
	var b := _rig()
	tree.root.add_child(b)
	for motion: Array in [["walk_back", 0.0, -4.0], ["strafe_l", -4.0, 0.0], ["strafe_r", 4.0, 0.0], ["run", 0.0, 4.0]]:
		b.animate(0.15, {"state": "idle", "speed": 4.0, "side": motion[1], "forward": motion[2]})
		check_eq(b._clip, motion[0], "Bewegungsrichtung entscheidet auch bei vollem Stick")
	b.animate(0.18, {"state": "block", "speed": 1.8, "forward": -1.8})
	check_eq(b._clip, "walk_back", "Beine gehen beim Blocken")
	var arm := b._skel.find_bone("LeftForeArm")
	check(b._guard.has(arm) and b._skel.get_bone_pose_rotation(arm).is_equal_approx(b._guard[arm]), "Schildarm bleibt in Deckung")
	var forearm := b._skel.global_transform * b._skel.get_bone_global_pose(arm)
	var shield := forearm * b._shield_node.transform
	check(shield.origin.z < forearm.origin.z and shield.basis.y.normalized().dot(Vector3.FORWARD) > 0.8, "Schildfläche vor dem Arm und nach außen")
	b.free()


func test_helmet_orientation_and_soles() -> void:
	if not SeRig.available():
		check(true, "Modell fehlt")
		return
	var b := _rig()
	tree.root.add_child(b)
	b.animate(0.25, {"state": "idle", "speed": 0.0})
	var sk := b._skel
	var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
	var visor := head * b._helm.transform
	check(visor.basis.z.normalized().dot(Vector3.FORWARD) > 0.7, "Visier zeigt nach vorn")
	check(visor.origin.y > head.origin.y + 0.1, "Helm sitzt oberhalb des Halses")
	for side: String in ["Right", "Left"]:
		var foot := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Foot"))
		var heel := foot * Vector3(9.0 if side == "Right" else -9.0, -2.0, -13.6)
		check(absf(heel.y) < 0.023, "Ferse im Stand am Sand (%s)" % heel)
	b.free()
