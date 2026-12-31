extends SeTestCase
## Zerstückelung im Spiel: Folgen am Kämpfer, abgetrennte Glieder als Waffe, Verbluten (Regeln selbst: addons/se_gore).


func _with_gore(changes: Dictionary, body: Callable) -> void:
	var g: Dictionary = SeGore.cfg()
	var keep := g.duplicate(true)
	for k: String in changes:
		g[k] = changes[k]
	body.call()
	for k: String in keep:
		g[k] = keep[k]


func test_fighter_loses_arm_and_switches_hand() -> void:
	var f := SeFighter.new()
	f.visual = false
	f.setup("enemy", 80.0, 4.0, "sword", true, Color.RED)
	var r := f.sever("armR")
	var dropped: Array = r["dropped"]
	check(dropped.any(func(w: SeWeapon) -> bool: return w.id == "sword"), "Schwert fällt mit dem Arm")
	check(f.weapon.is_fists(), "keine Waffe mehr")
	check(f.shield != null, "Schild bleibt im linken Arm")
	var old := f.equip(SeWeapon.new("club"))
	check_eq(f.weapon.id, "club", "linke Hand nimmt die Keule")
	check(f.shield == null and old != null and old.id == "shield", "dafür muss der Schild weg")
	check(f.bleed > 0.0, "blutet")
	f.free()
	var g := SeFighter.new()
	g.visual = false
	g.setup("enemy", 80.0, 4.0, "sword", false, Color.RED)
	g.sever("armL")
	check(not g.can_hold("shield"), "ohne linken Arm kein Schild")
	g.sever("legR")
	check(g.speed < 4.0 and not g.can_dodge(), "Bein ab: langsam, kein Ausweichen")
	var r2 := g.sever("armR")
	check(bool(r2["dead"]) and not g.alive(), "beide Arme ab: besiegt")
	g.free()


func test_bleeding_out() -> void:
	var f := SeFighter.new()
	f.visual = false
	f.setup("enemy", 5.0, 4.0, "sword", false, Color.RED)
	f.sever("legL")
	for i in 600:
		f.step(1.0 / 60.0)
	check(not f.alive() and f.bled_out, "verblutet")
	f.free()


func test_arena_dismemberment_and_limb_weapons() -> void:
	_with_gore({"chance": {"sword": {"light": 0.9, "heavy": 1.0}, "club": {"light": 0.0, "heavy": 0.0}, "limb": {"light": 0.0, "heavy": 0.0}, "fists": {"light": 0.0, "heavy": 0.0}}}, func() -> void:
		var severs := 0
		var limbs_seen := 0
		var limb_used := false
		for s in range(1, 7):
			var a := SeArena.new()
			a.duel = true
			a.seed_value = s
			a.start(false)
			var t := 0.0
			while t < 240.0 and a.result == "":
				a.step(1.0 / 60.0)
				t += 1.0 / 60.0
				for p: Dictionary in a.pickups:
					if (p["weapon"] as SeWeapon).id == "limb":
						limbs_seen += 1
				for f in a.fighters():
					if f.weapon.id == "limb":
						limb_used = true
			check(a.result != "", "Kampf %d endet trotz Zerstückelung" % s)
			if a.result == "won":
				check_eq(a.kills, 3, "alle drei gezählt (auch verblutet)")
			severs += int(a.stats["severs"])
			for c in a.get_children():
				c.free()
			a.free()
		check(severs > 0, "es fliegen Glieder (%d)" % severs)
		check(limbs_seen > 0, "abgetrennte Glieder liegen als Waffe im Sand")
		check(limb_used, "jemand hebt ein Glied auf und kämpft damit"))
