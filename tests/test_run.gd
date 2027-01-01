extends SeTestCase
## Durchlauf (SeRun), Kombos, Ausfallschritt, Zielhilfe und die Regeln, die Gegner fair halten.

const DT := 1.0 / 60.0


func _arena(duel: bool = false) -> SeArena:
	var a := SeArena.new()
	a.duel = duel
	a.seed_value = 4
	a.start(false)
	return a


func _free(a: SeArena) -> void:
	for c in a.get_children():
		c.free()
	a.free()


func _slay(a: SeArena) -> void:
	for e in a.alive_enemies():
		e.take_hit({"damage": 999.0, "stagger": 0.0, "knock": 0.0}, Vector3.ZERO)
		a._enemy_down(e, "Test", false)


func test_run_through_all_rounds() -> void:
	var a := _arena()
	var starts: Array[int] = []
	a.round_started.connect(func(i: int) -> void: starts.append(i))
	var last_fame := 0
	for r in a.run.count():
		check_eq(a.run.index, r, "Runde %d" % (r + 1))
		check_eq(a.alive_enemies().size(), (a.run.now()["foes"] as Array).size(), "alle Gegner da")
		_slay(a)
		a.step(DT)
		check(a.run.fame > last_fame, "Ruhm wächst (%d)" % a.run.fame)
		last_fame = a.run.fame
		if r == a.run.count() - 1:
			break
		check_eq(a.phase, SeArena.BREATHER, "Atempause")
		check_eq(a.result, "", "Durchlauf läuft weiter")
		for i in 400:
			a.step(DT)
			if a.phase == SeArena.FIGHT:
				break
	check_eq(a.result, "won", "nach der letzten Runde gewonnen")
	check_eq(starts.size(), a.run.count() - 1, "jede weitere Runde angesagt")
	check(a.run.taken.size() >= a.run.count() - 1, "nach jeder Runde eine Gabe")
	_free(a)


func test_gifts_apply() -> void:
	var a := _arena()
	var p := a.player
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	p.hp = 40.0
	var offer := a.run.roll(rng, p)
	check_eq(offer.size(), 3, "drei zur Auswahl")
	check(offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "keine doppelt")
	a.run.take("salve", p)
	check_near(p.hp, 40.0 + p.max_hp * 0.6, "Salbe heilt", 0.01)
	a.run.take("heart", p)
	check_near(p.max_hp, 145.0, "mehr Leben", 0.01)
	a.run.take("strength", p)
	check_near(p.power, 1.15, "mehr Schaden", 0.001)
	var before := p.timings(SeCombat.LIGHT)[0]
	a.run.take("swift", p)
	check(p.timings(SeCombat.LIGHT)[0] < before, "schneller")
	p.hp = p.max_hp
	for i in 20:
		check(not a.run.roll(rng, p).has("salve"), "keine Salbe bei vollem Leben")
	check(a.run.clear_round(20.0) > 0 and a.run.picks == 1, "eine Gabe")
	a.run.clear_round(80.0)
	check_eq(a.run.picks, 2, "tobende Menge: zwei Gaben")
	for id: String in SeRun.cfg()["gifts"]:
		check(tr("GIFT_" + id.to_upper()) != "GIFT_" + id.to_upper(), "Text für %s" % id)
	_free(a)


func test_enemy_is_slower_than_player() -> void:
	var types: Dictionary = SeRun.cfg()["types"]
	for id: String in types:
		var e := SeFighter.new()
		e.visual = false
		e.setup("enemy", 50.0, float(types[id]["speed"]), "sword", false, Color.WHITE)
		e.configure(types[id])
		check(e.timings(SeCombat.LIGHT)[0] >= 0.42, "%s: Schlag ist zu sehen (%.2f s)" % [id, e.timings(SeCombat.LIGHT)[0]])
		check(e.speed < 4.0, "%s läuft langsamer als der Spieler" % id)
		e.free()


func test_combo_chain_and_finisher() -> void:
	var a := _arena(true)
	var p := a.player
	for i in 3:
		check(p.try_attack(SeCombat.LIGHT), "Schlag %d" % (i + 1))
		check_eq(p.combo, i, "Folge zählt")
		check_eq(p.finisher(), i == 2, "nur der dritte ist der Abschluss")
		check(not p.try_attack(SeCombat.LIGHT), "nicht mitten im Ausholen")
		for k in 200:
			p.step(DT)
			if p.can_chain() or p.state == SeFighter.IDLE:
				break
	check_eq(p.combo, 0, "danach von vorn")
	_free(a)


func test_lunge_reaches_target_and_stops() -> void:
	var a := _arena(true)
	var p := a.player
	var e := a.enemies[0]
	p.position = Vector3.ZERO
	p.facing = Vector3.FORWARD
	e.position = Vector3(0, 0, -(p.reach().x + 1.0))
	check(a.seats[0].aim(Vector3.ZERO) == e or a.seats[0].aim(Vector3.ZERO) != null, "Zielhilfe findet Gegner vorn")
	p.try_attack(SeCombat.LIGHT, e.position)
	while p.state != SeFighter.RECOVER:
		p.step(DT)
	var gap := p.position.distance_to(e.position)
	check(gap < p.reach().x, "steht in Reichweite (%.2f)" % gap)
	check(gap > 0.8, "läuft nicht in den Gegner")
	p.facing = Vector3.BACK
	e.position = p.position + Vector3.FORWARD * 2.0
	a.enemies[1].position = Vector3(9, 0, 0)
	a.enemies[2].position = Vector3(-9, 0, 0)
	check(a.seats[0].aim(Vector3.ZERO) == null, "keine Hilfe nach hinten")
	_free(a)


func test_mercy_and_poise() -> void:
	var a := _arena(true)
	var hit := {"damage": 5.0, "stagger": 0.25, "knock": 0.0}
	a.player.take_hit(hit, Vector3.ZERO)
	check(a.player.iframes > a.player.state_t, "Spieler hat nach dem Taumeln Schutz")
	var e := a.enemies[0]
	e.take_hit(hit, Vector3.ZERO)
	while e.state == SeFighter.STAGGER:
		e.step(DT)
	var hp := e.hp
	e.take_hit(hit, Vector3.ZERO)
	check(e.hp < hp and e.state != SeFighter.STAGGER, "leichter Treffer: Schaden, aber kein Dauertaumeln")
	e.take_hit({"damage": 5.0, "stagger": 0.7, "knock": 0.0}, Vector3.ZERO)
	check_eq(e.state, SeFighter.STAGGER, "schwerer Treffer wirft immer um")
	_free(a)


func test_pause_between_attackers() -> void:
	var t := SeTokens.new()
	t.gap = 1.0
	var a := RefCounted.new()
	var b := RefCounted.new()
	t.add(a, 0)
	t.add(b, 0)
	t.cool([a, b], 9.0)
	var dist := func(_m: Object) -> float: return 1.0
	t.grant([a, b], dist)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	t.release(rng)
	check(t.grant([b], dist) == null, "erst Atempause")
	t.cool([b], 1.4)
	check(t.grant([b], dist) == b, "dann der Nächste")


func test_idle_player_loses() -> void:
	var a := _arena()
	a.bots.append(func(_delta: float) -> void: pass)
	while a.result == "" and a.time < 120.0:
		a.step(DT)
	check_eq(a.result, "lost", "wer nichts tut, verliert (%.0f s)" % a.time)
	check(a.time > 8.0, "aber nicht sofort (%.0f s)" % a.time)
	_free(a)
