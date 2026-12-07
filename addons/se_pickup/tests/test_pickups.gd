extends SeTestCase
## Aufheben: Ablegen, Flugbahn, nächster Gegenstand, Filter, Greifweite, Essbares (nur dieses System + se_weapons, se_shared).


func test_drop_fly_and_take() -> void:
	var f := SePickups.new()
	var seen := []
	f.dropped.connect(func(p: Dictionary) -> void: seen.append(p))
	f.drop(SeWeapon.fists(), Vector3.ZERO)
	var broken := SeWeapon.new("club")
	broken.wear(999.0)
	f.drop(broken, Vector3.ZERO)
	check(f.items.is_empty() and seen.is_empty(), "Fäuste und Zerbrochenes bleiben nicht liegen")
	f.drop(SeWeapon.new("club"), Vector3(3, 0, 0), Vector3(10, 0, 0))
	f.drop(SeWeapon.new("sword"), Vector3(5, 0, 0))
	check_eq(seen.size(), 2, "Signal je Gegenstand")
	check_eq(f.nearest(Vector3.ZERO), 1, "Fliegendes zählt erst nach der Landung")
	f.step(1.0)
	check_eq(f.nearest(Vector3.ZERO), 0, "gelandet: die Keule ist näher")
	check_eq(f.nearest(Vector3.ZERO, func(id: String) -> bool: return id != "club"), 1, "Filter: wer was halten kann")
	check_eq(f.in_reach(Vector3.ZERO), -1, "zu weit zum Greifen")
	check_eq(f.in_reach(Vector3(3.5, 0, 0)), 0, "in Greifweite")
	var w := f.take(0)
	check(w.id == "club" and f.items.size() == 1, "aufgehoben und weg")
	f.free()


func test_bounds_and_consumable() -> void:
	var f := SePickups.new()
	f.bounds = func(p: Vector3) -> Vector3: return p.limit_length(2.0)
	f.drop(SeWeapon.new("bread"), Vector3(9, 0, 0))
	check_near(f.pos(0).length(), 2.0, "bleibt im Feld", 1e-5)
	check(SePickups.is_consumable(f.weapon(0)) and not SePickups.is_consumable(SeWeapon.new("sword")), "Brot wird gegessen")
	f.free()
