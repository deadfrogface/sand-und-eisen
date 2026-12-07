extends SeTestCase
## Kampfregeln: Waffen nutzen sich ab und brechen, Treffer, Block, Parade, Gunst der Menge, KI-Entscheidungen, Input-Puffer.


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


func test_crowd_loves_variety() -> void:
	var c := SeCrowd.new()
	var a := c.event("hit")
	var b := c.event("hit")
	var d := c.event("hit")
	check(a > b and b > d, "dreimal dasselbe wird langweilig")
	check(c.event("parry") > d, "Abwechslung zählt")
	c.idle = 0.0
	var f := c.favor
	c.tick(1.0)
	check_eq(c.favor, f, "kurz nichts tun ist okay")
	c.tick(10.0)
	check(c.favor < f, "Langeweile kostet Gunst")
	c.event("hurt")
	c.favor = 70.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	check(c.can_gift(), "Geschenk ab 60")
	check(c.take_gift(rng) in ["sword", "club", "shield"], "wirft eine Waffe")
	check_eq(c.favor, 10.0, "kostet Gunst")
	check_eq(c.take_gift(rng), "", "nicht zweimal")


func test_brain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	check_eq(SeBrain.decide({"dist": 5.0, "reach": 2.0, "fists": true, "pickup_dist": 3.0}, rng), SeBrain.FETCH, "ohne Waffe: Waffe holen")
	var s := {"dist": 1.8, "reach": 2.0, "has_token": true, "ready": true}
	var acts := {}
	for i in 50:
		acts[SeBrain.decide(s, rng)] = true
	check(acts.has(SeBrain.ATTACK) and acts.has(SeBrain.HEAVY) and acts.size() == 2, "mit Token in Reichweite: angreifen, manchmal schwer")
	check_eq(SeBrain.decide({"dist": 8.0, "reach": 2.0, "has_token": true}, rng), SeBrain.APPROACH, "mit Token: ran")
	check_eq(SeBrain.decide({"dist": 2.0, "reach": 2.0, "has_token": false}, rng), SeBrain.RETREAT, "ohne Token: Abstand")
	check_eq(SeBrain.decide({"dist": 4.0, "reach": 2.0, "has_token": false}, rng), SeBrain.CIRCLE, "ohne Token: kreisen")
	var blocks := 0
	for i in 200:
		if SeBrain.decide({"dist": 2.0, "reach": 2.0, "threatened": true, "has_shield": true}, rng) == SeBrain.BLOCK:
			blocks += 1
	check(blocks > 40 and blocks < 140, "blockt manchmal (%d/200)" % blocks)


func test_input_buffer() -> void:
	var b := SeInputBuffer.new()
	b.press("light", 1.0)
	check(not b.take("heavy", 1.1, 0.25), "andere Taste nicht")
	check(b.take("light", 1.2, 0.25), "kurz danach noch da")
	check(not b.take("light", 1.2, 0.25), "nur einmal")
	b.press("light", 1.0)
	check(not b.take("light", 1.5, 0.25), "zu alt")
