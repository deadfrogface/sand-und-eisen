extends SeTestCase
## Werfen: Bahn, Treffer, Ränge, Landung, Wurfschaden (nur dieses System + se_weapons, se_shared).


func _thrower(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	return n


func _fly(f: SeThrows) -> void:
	var n := 0
	while not f.items.is_empty() and n < 600:
		f.step(1.0 / 60.0)
		n += 1


func test_hit_target_then_land() -> void:
	var f := SeThrows.new()
	var me := _thrower(Vector3.ZERO)
	var foe := _thrower(Vector3(0, 0, 5))
	f.targets = func() -> Array: return [me, foe]
	f.can_hit = func(_o: Node3D, _t: Node3D) -> bool: return true
	var got := []
	f.hit.connect(func(o: Node3D, t: Node3D, w: SeWeapon) -> void: got.append([o, t, w.id]))
	f.landed.connect(func(w: SeWeapon, at: Vector3) -> void: got.append(["land", at.distance_to(foe.position) < 1.0]))
	var club := SeWeapon.new("club")
	f.launch(club, me, Vector3(0, 0, 1), foe)
	_fly(f)
	check_eq(got.size(), 2, "Treffer und Landung")
	check(got[0][0] == me and got[0][1] == foe and got[0][2] == "club", "trifft das Ziel, nicht den Werfer")
	check_eq(got[1], ["land", true], "liegt neben dem Ziel")
	check(club.durability < club.max_durability, "Aufprall nutzt ab")
	me.free()
	foe.free()
	f.free()


func test_into_stands_and_shatter() -> void:
	var f := SeThrows.new()
	f.radius = 13.0
	var me := _thrower(Vector3.ZERO)
	f.targets = func() -> Array: return []
	var stands := []
	f.into_stands.connect(func(_o: Node3D, w: SeWeapon) -> void: stands.append(w.id))
	f.launch(SeWeapon.new("head"), me, Vector3(1, 0, 0), null)
	_fly(f)
	check_eq(stands, ["head"], "ohne Ziel fliegt es in die Ränge")
	var broke := []
	f.shattered.connect(func(w: SeWeapon, _at: Vector3) -> void: broke.append(w.id))
	var target := _thrower(Vector3(0, 0, 3))
	f.launch(SeWeapon.new("head", 1.0), me, Vector3(0, 0, 1), target)  # Ziel ohne Treffer-Erlaubnis
	f.can_hit = func(_o: Node3D, _t: Node3D) -> bool: return false
	f.targets = func() -> Array: return [me]
	_fly(f)
	check_eq(broke, ["head"], "fast kaputt: zerbricht beim Aufprall")
	target.free()
	me.free()
	f.free()


func test_resolve_and_pick() -> void:
	var open := SeThrows.resolve_hit(SeWeapon.new("sword"), false)
	var blk := SeThrows.resolve_hit(SeWeapon.new("sword"), true)
	check_eq(float(open["damage"]), float(SeWeapons.def("sword")["throwDmg"]), "voller Wurfschaden")
	check(float(blk["damage"]) < float(open["damage"]) and float(blk["stagger"]) == 0.0 and float(blk["shield_wear"]) > 0.0, "geblockt: wenig, Schild nutzt ab")
	var a := _thrower(Vector3(0, 0, 4))
	var b := _thrower(Vector3(0, 0, 8))
	var c := _thrower(Vector3(0, 0, -3))
	check(SeThrows.pick_target(Vector3.ZERO, Vector3(0, 0, 1), [b, c, a]) == a, "nächstes Ziel vorn")
	check(SeThrows.pick_target(Vector3.ZERO, Vector3(0, 0, 1), [c]) == null, "hinten zählt nicht")
	for n in [a, b, c]:
		n.free()
