extends SeTestCase
## Verletzungen als Regel: Abtrennen, Körperteil, Folgen, Wucht, Helme, Zustand SeWounds (nur dieses System + se_weapons, se_shared).


func _with_gore(changes: Dictionary, body: Callable) -> void:
	var g: Dictionary = SeGore.cfg()
	var keep := g.duplicate(true)
	for k: String in changes:
		g[k] = changes[k]
	body.call()
	for k: String in keep:
		g[k] = keep[k]


func test_chance_rules() -> void:
	var d := {"hp_ratio": 0.8, "lethal": false, "look": ""}
	check_eq(SeGore.chance("club", "heavy", "armR", d), 0.0, "Keule trennt nie ab")
	check_eq(SeGore.chance("fists", "heavy", "armR", d), 0.0, "Fäuste trennen nie ab")
	var light := SeGore.chance("sword", "light", "armL", d)
	var heavy := SeGore.chance("sword", "heavy", "armL", d)
	var lethal := SeGore.chance("sword", "heavy", "armL", {"hp_ratio": 0.0, "lethal": true, "look": ""})
	check(light > 0.0 and heavy > light and lethal > heavy, "leicht < schwer < tödlich (%.2f %.2f %.2f)" % [light, heavy, lethal])
	check_eq(SeGore.chance("sword", "heavy", "head", d), 0.0, "Kopf nicht bei vollem Leben")
	check(SeGore.chance("sword", "heavy", "head", {"hp_ratio": 0.0, "lethal": true, "look": ""}) > 0.0, "Kopf beim tödlichen Schlag")
	var bare := SeGore.chance("sword", "heavy", "armR", d)
	var armored := SeGore.chance("sword", "heavy", "armR", {"hp_ratio": 0.8, "lethal": false, "look": "murmillo"})
	check(armored < bare, "Armschiene schützt")
	check_eq(SeGore.chance("sword", "heavy", "armL", {"blocked": true}), 0.0, "geblockt trennt nie ab")


func test_pick_part_skips_missing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 200:
		var p := SeGore.pick_part("light", ["armR", "legR"], rng)
		check(p in ["armL", "legL"], "nur vorhandene Teile (%s)" % p)
		if p not in ["armL", "legL"]:
			return
	check_eq(SeGore.pick_part("light", ["armR", "armL", "legR", "legL"], rng), "", "nichts mehr da")


func test_effects() -> void:
	var e := SeGore.effects(["legL"])
	check(float(e["speed"]) < 1.0 and not bool(e["dodge"]), "ohne Bein langsam, kein Ausweichen")
	check(bool(SeGore.effects(["armR"])["alive"]), "ein Arm reicht zum Leben")
	check(not bool(SeGore.effects(["armR", "armL"])["alive"]), "ohne beide Arme ist Schluss")
	check(not bool(SeGore.effects(["head"])["alive"]), "ohne Kopf tot")
	check(float(SeGore.effects(["armR", "legL"])["bleed"]) > float(SeGore.effects(["armR"])["bleed"]), "mehr Wunden, mehr Blut")


func test_gore_can_be_switched_off() -> void:
	_with_gore({"enabled": false}, func() -> void:
		check_eq(SeGore.chance("sword", "heavy", "armL", {"lethal": true}), 0.0, "aus heißt aus"))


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


func test_wounds_state() -> void:
	var w := SeWounds.new("murmillo")
	check_eq(w.helmet, SeGore.helmet_max("murmillo"), "Helm je Rüstungsart")
	check(w.add("armR", SeGore.SEVER) and w.bleed > 0.0, "Arm ab: blutet")
	check(not w.add("armR", SeGore.BREAK), "was fehlt, bricht nicht mehr")
	check(w.add("legL", SeGore.BREAK) and not bool(w.effects()["dodge"]), "Bein gebrochen: kein Ausweichen")
	check(not w.add("legL", SeGore.BREAK), "nur einmal brechen")
	var through := w.helmet_absorb("club", 20.0)
	check(through < 20.0 and not w.helmet_broke, "Helm fängt ab")
	var n := 0
	while not w.helmet_broke and n < 50:
		w.helmet_absorb("club", 20.0)
		n += 1
	check(w.helmet_broke and w.helmet == 0.0, "Helm zerbricht (%d)" % n)
	check(w.add("head", SeGore.CRUSH) and not bool(w.effects()["alive"]), "Schädel: tot")
	check(SeWounds.stagger_for(SeGore.SEVER) > SeWounds.stagger_for(SeGore.BREAK), "Abtrennen wirft länger zurück")
