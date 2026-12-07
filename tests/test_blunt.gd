extends SeTestCase
## Wucht, Helme, Werfen und Anfeuern: Regeln (SeGore, SeCrowd), Folgen am Kämpfer, Würfe in der Arena.


func _with(section: String, changes: Dictionary, body: Callable) -> void:
	var g: Dictionary = SeConfig.rules()[section]
	var keep := g.duplicate(true)
	for k: String in changes:
		g[k] = changes[k]
	body.call()
	for k: String in keep:
		g[k] = keep[k]


func _fighter(weapon_id: String, shield: bool, look: String = "secutor") -> SeFighter:
	var f := SeFighter.new()
	f.visual = false
	f.setup("enemy", 80.0, 4.0, weapon_id, shield, Color.RED, look)
	return f


func test_profiles() -> void:
	check_eq(SeGore.profile("sword"), "blade", "Schwert schneidet")
	for id in ["club", "limb", "head", "shield"]:
		check_eq(SeGore.profile(id), "blunt", "%s ist Wucht" % id)
	check_eq(SeGore.profile("fists"), "none", "Fäuste: weder noch")


func test_blunt_breaks_but_never_severs() -> void:
	var d := {"hp_ratio": 0.8, "lethal": false, "look": ""}
	var light := SeGore.blunt_chance("light", "armR", d)
	var heavy := SeGore.blunt_chance("heavy", "armR", d)
	check(heavy > light and light >= 0.0, "schwer bricht eher (%.2f > %.2f)" % [heavy, light])
	check(SeGore.blunt_chance("heavy", "armR", {"look": "murmillo"}) < heavy, "Armschiene hilft etwas")
	check(SeGore.blunt_chance("heavy", "armR", {"look": "murmillo"}) > 0.0, "aber bricht trotzdem")
	check_eq(SeGore.blunt_chance("heavy", "armR", {"broken": ["armR"]}), 0.0, "schon gebrochen")
	check_eq(SeGore.blunt_chance("heavy", "legL", {"blocked": true}), 0.0, "geblockt bricht nichts")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for i in 400:
		seen[SeGore.trauma("club", "heavy", "armR", {"lethal": true}, rng)] = true
	check(seen.has(SeGore.BREAK) and not seen.has(SeGore.SEVER), "Keule bricht, trennt nie ab")
	for i in 400:
		check(SeGore.trauma("sword", "heavy", "armR", {"lethal": true}, rng) != SeGore.BREAK, "Klinge bricht nicht")


func test_crush_needs_broken_helmet() -> void:
	var lethal := {"lethal": true, "hp_ratio": 0.0}
	check_eq(SeGore.blunt_chance("heavy", "head", lethal.merged({"helmet": 5.0})), 0.0, "Helm schützt den Schädel")
	check_eq(SeGore.blunt_chance("heavy", "head", {"helmet": 0.0, "hp_ratio": 0.9}), 0.0, "nicht bei vollem Leben")
	check(SeGore.blunt_chance("heavy", "head", lethal.merged({"helmet": 0.0})) > 0.5, "ohne Helm, tödlich: Schädel bricht")
	check_eq(SeGore.blunt_chance("light", "head", {"helmet": 0.0, "hp_ratio": 0.1}), 0.0, "leichte Schläge zertrümmern nicht")


func test_helmet_absorbs_and_breaks() -> void:
	var f := _fighter("sword", false, "murmillo")
	var start := f.helmet
	check(start > 0.0, "Murmillo hat einen Helm")
	var through := f.helmet_absorb("sword", 10.0)
	check(through < 10.0, "Helm nimmt Schaden weg (%.1f)" % through)
	var after_blade := start - f.helmet
	f.helmet = start
	f.helmet_absorb("club", 10.0)
	check(start - f.helmet > after_blade, "Wucht nutzt Helme stärker ab")
	var n := 0
	while not f.helmet_broke and n < 50:
		f.helmet_absorb("club", 9.0)
		n += 1
	check(f.helmet_broke and f.helmet <= 0.0, "Helm zerbricht irgendwann (%d Schläge)" % n)
	check_eq(f.helmet_absorb("club", 9.0), 9.0, "ohne Helm voller Schaden")
	f.free()


func test_broken_limbs() -> void:
	var f := _fighter("sword", true)
	var r := f.injure("armR", SeGore.BREAK)
	check((r["dropped"] as Array).any(func(w: SeWeapon) -> bool: return w.id == "sword"), "gebrochener Arm lässt fallen")
	check(f.alive() and f.bleed == 0.0, "Bruch blutet nicht")
	check(f.shield != null, "linke Hand hält den Schild")
	f.equip(SeWeapon.new("club"))
	check(f.weapon.id == "club" and f.shield == null, "eine Hand: nur ein Teil")
	f.injure("legL", SeGore.BREAK)
	check(f.speed < 4.0 and not f.can_dodge(), "gebrochenes Bein: langsamer, kein Ausweichen")
	check(f.speed > 4.0 * float(SeGore.cfg()["legSpeed"]), "aber schneller als ohne Bein")
	var r2 := f.injure("armL", SeGore.BREAK)
	check(bool(r2["dead"]) and not f.alive(), "beide Arme gebrochen: besiegt")
	f.free()
	var g := _fighter("club", false)
	g.helmet = 0.0
	var r3 := g.injure("head", SeGore.CRUSH)
	check(bool(r3["dead"]), "Schädel eingeschlagen: tot")
	g.free()


func test_crowd_appeal_boost_and_catch() -> void:
	var c := SeCrowd.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	c.favor = 5.0
	var r := c.appeal(rng)
	check(bool(r["ok"]) and String(r["gift"]) == "", "kalte Menge gibt nichts")
	check(not bool(c.appeal(rng)["ok"]), "Abklingzeit")
	c.tick(30.0)
	c.favor = 100.0
	var r2 := c.appeal(rng)
	check(String(r2["gift"]) != "" and c.boost_t > 0.0, "volle Gunst: Geschenk und Verdopplung")
	check(c.favor < 100.0, "Geschenk kostet Gunst")
	var f0 := c.favor
	c.event("hit")
	var boosted := c.favor - f0
	c.boost_t = 0.0
	c.recent.clear()
	var f1 := c.favor
	c.event("hit")
	check(boosted > c.favor - f1 + 0.01, "während der Verdopplung zählt mehr (%.1f)" % boosted)
	var d := SeCrowd.new()
	d.favor = 10.0
	d.catch_item("head", rng)
	var head_gain := d.favor - 10.0
	var e := SeCrowd.new()
	e.favor = 10.0
	e.catch_item("sword", rng)
	check(head_gain > e.favor - 10.0, "ein Kopf begeistert mehr als ein Schwert")
	var first := head_gain
	var before := d.favor
	d.catch_item("head", rng)
	check(d.favor - before < first, "Wiederholung langweilt")


func _arena() -> SeArena:
	var a := SeArena.new()
	a.seed_value = 1
	a.start(false)
	return a


func _free(a: SeArena) -> void:
	for c in a.get_children():
		c.free()
	a.free()


func _fly(a: SeArena) -> void:
	var n := 0
	while not a.throws.is_empty() and n < 600:
		a.step(1.0 / 60.0)
		n += 1


func test_throw_into_crowd() -> void:
	var a := _arena()
	var p := a.player
	for e in a.alive_enemies():
		e.position = Vector3(0, 0, -6)  # hinter dem Spieler
		e.stagger(5.0)
	p.position = Vector3.ZERO
	p.facing = Vector3(0, 0, 1)
	p.equip(SeWeapon.new("head"))
	var before := a.crowd.favor
	check(a.throw_item(p, null, true), "Wurf geht los")
	check(p.weapon.is_fists(), "Hand ist leer")
	_fly(a)
	check(a.throws.is_empty(), "Wurf ist angekommen")
	check_eq(int(a.stats.get("crowdThrows", 0)), 1, "landet in den Rängen")
	check(a.crowd.favor > before, "Menge jubelt (%.0f → %.0f)" % [before, a.crowd.favor])
	_free(a)


func test_throw_hits_enemy() -> void:
	var a := _arena()
	var p := a.player
	var enemies := a.alive_enemies()
	var t := enemies[0]
	for e in enemies:
		e.position = Vector3(8, 0, 8)
		e.stagger(5.0)
	t.position = Vector3(0, 0, 5)
	p.position = Vector3.ZERO
	p.facing = Vector3(0, 0, 1)
	p.equip(SeWeapon.new("limb"))
	var hp := t.hp
	check(a.throw_item(p), "wirft aufs Ziel vorn")
	_fly(a)
	check(t.hp < hp, "Gegner getroffen (%.0f → %.0f)" % [hp, t.hp])
	check(a.pickups.any(func(q: Dictionary) -> bool: return (q["weapon"] as SeWeapon).id == "limb"), "Glied liegt danach im Sand")
	_free(a)


func test_arena_with_heavy_blunt_trauma() -> void:
	_with("gore", {"blunt": {"break": {"light": 0.06, "heavy": 0.3}, "crush": {"light": 0.0, "heavy": 1.0}, "lethalBonus": 0.4, "armorAgainstBreak": 0.5}}, func() -> void:
		var breaks := 0
		var crushes := 0
		for s in range(1, 9):
			var a := SeArena.new()
			a.seed_value = s
			a.start(false)
			for e in a.alive_enemies():
				e.equip(SeWeapon.new("club"))
			a.player.max_hp = 400.0
			a.player.hp = 400.0
			a.player.equip(SeWeapon.new("club"))
			var t := 0.0
			while t < 240.0 and a.result == "":
				a.step(1.0 / 60.0)
				t += 1.0 / 60.0
			check(a.result != "", "Kampf %d endet" % s)
			for f in a.fighters():
				breaks += f.broken.filter(func(x: String) -> bool: return x != "head").size()
				crushes += int(f.broken.has("head"))
			_free(a)
		check(breaks > 0, "Knochen brechen (%d)" % breaks)
		check(crushes > 0, "Schädel werden eingeschlagen (%d)" % crushes))
