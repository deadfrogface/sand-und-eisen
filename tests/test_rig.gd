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
	for n: String in ["idle", "walk", "run", "block", "hit", "death", "slash", "slash_heavy", "bash"]:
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
