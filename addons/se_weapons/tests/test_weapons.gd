extends SeTestCase
## Waffen mit Haltbarkeit: Abnutzung, Bruch, Trefferzone, Block, Parade (nur dieses System + se_shared).


func test_weapon_wears_and_breaks() -> void:
	var w := SeWeapon.new("club")
	check_eq(w.ratio(), 1.0, "neu")
	var broke := false
	for i in 100:
		if w.wear(1.0):
			broke = true
			break
	check(broke and w.broken(), "Keule bricht irgendwann")
	check(not w.wear(1.0), "bricht nur einmal")
	var f := SeWeapon.fists()
	check(not f.wear(50.0) and not f.broken(), "Fäuste brechen nie")


func test_arc() -> void:
	check(SeCombat.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -1.5), 2.0, 90.0), "vorne in Reichweite")
	check(not SeCombat.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -3.0), 2.0, 90.0), "zu weit")
	check(not SeCombat.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, 1.5), 2.0, 90.0), "hinten")
	check(not SeCombat.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(1.5, 0, -0.2), 2.0, 90.0), "seitlich außerhalb")


func test_hit_block_parry() -> void:
	var sword := SeWeapon.new("sword")
	var open := SeCombat.resolve(sword, SeCombat.LIGHT, {"blocking": false})
	check_eq(float(open["damage"]), 14.0, "voller Schaden")
	check(float(open["attacker_wear"]) > 0.0, "Schwert nutzt sich ab")
	var heavy := SeCombat.resolve(sword, SeCombat.HEAVY, {"blocking": false})
	check(float(heavy["damage"]) > float(open["damage"]) and float(heavy["attacker_wear"]) > float(open["attacker_wear"]), "schwer: mehr Schaden, mehr Abnutzung")
	var sh := SeWeapon.new("shield")
	var blk := SeCombat.resolve(sword, SeCombat.LIGHT, {"blocking": true, "front": true, "block_age": 1.0, "shield": sh, "weapon": SeWeapon.fists()})
	check(bool(blk["blocked"]) and float(blk["damage"]) < 3.0, "Schild hält fast alles")
	check_eq(String(blk["defender_item"]), "shield", "Schild nutzt sich ab")
	var back := SeCombat.resolve(sword, SeCombat.LIGHT, {"blocking": true, "front": false, "block_age": 1.0, "shield": sh})
	check(not bool(back["blocked"]), "von hinten hilft kein Block")
	var parry := SeCombat.resolve(SeWeapon.new("club"), SeCombat.HEAVY, {"blocking": true, "front": true, "block_age": 0.05, "shield": sh})
	check(bool(parry["parried"]) and float(parry["damage"]) == 0.0 and float(parry["attacker_stagger"]) > 0.0, "Parade: kein Schaden, Angreifer taumelt")
	var wblk := SeCombat.resolve(sword, SeCombat.HEAVY, {"blocking": true, "front": true, "block_age": 1.0, "shield": null, "weapon": SeWeapon.new("club")})
	check(float(wblk["damage"]) > float(blk["damage"]) and String(wblk["defender_item"]) == "weapon", "mit der Waffe blocken hält weniger und nutzt sie ab")
	check(float(wblk["stagger"]) > 0.0, "schwerer Schlag bricht die Deckung an")


func test_catalog_and_timings() -> void:
	check_eq(SeWeapons.def("gibt-es-nicht")["name"], SeWeapons.def("fists")["name"], "Unbekanntes wird zu Fäusten")
	check(SeWeapons.all().has("sword") and SeWeapons.cfg().has("block"), "Katalog und Kampfregeln geladen")
	var sw := SeWeapon.new("sword")
	var light := SeCombat.timings(sw, SeCombat.LIGHT)
	var heavy := SeCombat.timings(sw, SeCombat.HEAVY)
	check(heavy[0] > light[0] and heavy[2] > light[2], "schwer: länger ausholen und erholen")
	check_eq(SeCombat.reach_of(sw, SeCombat.BASH), Vector2(float(SeWeapons.def("shield")["range"]), float(SeWeapons.def("shield")["arc"])), "Stoß nutzt den Schild")
	check_eq(SeWeapon.new("sword", 99.0).durability, float(SeWeapons.def("sword")["durability"]), "nicht über die Höchstwerte")
