extends SeTestCase
## Zu zweit: Plätze, Ziele der Gegner, kein Treffer unter Partnern, Aufhelfen, Rückkehr, Gaben für beide, Geräte je Spieler.

const DT := 1.0 / 60.0


func _arena(idle: bool = true) -> SeArena:
	var a := SeArena.new()
	a.coop = true
	a.seed_value = 7
	if idle:
		for i in 2:
			a.bots.append(func(_d: float) -> void: pass)
	a.start(false)
	return a


func _free(a: SeArena) -> void:
	for c in a.get_children():
		c.free()
	a.free()


func _fell(f: SeFighter) -> void:
	f.take_hit({"damage": 999.0, "stagger": 0.0, "knock": 0.0}, Vector3.ZERO)


func _slay(a: SeArena) -> void:
	for e in a.alive_enemies():
		_fell(e)
		a._enemy_down(e, "Test", false)


func test_two_seats_and_more_foes() -> void:
	var a := _arena()
	check_eq(a.seats.size(), 2, "zwei Plätze")
	check(a.seats[0].fighter != a.seats[1].fighter and a.seats[0].fighter.color != a.seats[1].fighter.color, "eigene Kämpfer, eigene Farben")
	check(a.seats[0].partner() == a.seats[1] and a.seats[1].partner() == a.seats[0], "Partner")
	check(a.enemies.size() > (a.run.now()["foes"] as Array).size(), "mehr Gegner")
	check(a.enemies[0].max_hp > float(SeRun.cfg()["types"]["tiro"]["hp"]), "zähere Gegner")
	check_eq(float(SeRun.cfg()["types"]["tiro"]["hp"]), 60.0, "Vorgabe bleibt unverändert")
	_free(a)
	var solo := SeArena.new()
	solo.start(false)
	check(solo.seats.size() == 1 and solo.seats[0].partner() == null, "allein: ein Platz")
	check_eq(solo.enemies.size(), 2, "allein: Gegnerzahl wie bisher")
	_free(solo)


func test_foes_split_between_players() -> void:
	var a := _arena()
	a.seats[0].fighter.position = Vector3(-8, 0, 0)
	a.seats[1].fighter.position = Vector3(8, 0, 0)
	a.enemies[0].position = Vector3(-5, 0, 0)
	a.enemies[1].position = Vector3(5, 0, 0)
	a.enemies[2].position = Vector3(5, 0, 2)
	a.director.step(DT)
	check(a.director.think[a.enemies[0]]["target"] == a.seats[0].fighter, "links greift links an")
	check(a.director.think[a.enemies[1]]["target"] == a.seats[1].fighter, "rechts greift rechts an")
	for i in 240:
		a.director.step(DT)
	check(a.director.groups.size() == 2, "je Spieler ein Angriffs-Token")
	_fell(a.seats[1].fighter)
	a.director.step(DT)
	for e in a.enemies:
		check(a.director.think[e]["target"] == a.seats[0].fighter, "nach dem Fall gehen alle auf den Partner")
	_free(a)


func test_no_friendly_fire() -> void:
	var a := _arena()
	var p := a.seats[0].fighter
	var q := a.seats[1].fighter
	for e in a.enemies:
		e.position = Vector3(0, 0, -12)
	p.position = Vector3.ZERO
	q.position = Vector3(0, 0, -1.2)
	p.facing = Vector3.FORWARD
	check(p.try_attack(SeCombat.HEAVY), "Schlag auf den Partner")
	for i in 120:
		p.step(DT)
		a.hits.resolve(a.fighters())
	check_eq(q.hp, q.max_hp, "Partner unverletzt")
	check(a.grabs.grabbable(p, a.fighters()) == null, "Partner nicht zu packen")
	a.enemies[0].position = Vector3(0, 0, -1.4)
	p.try_attack(SeCombat.HEAVY)
	for i in 120:
		p.step(DT)
		a.hits.resolve(a.fighters())
	check(a.enemies[0].hp < a.enemies[0].max_hp, "Gegner daneben wird getroffen")
	_free(a)


func test_help_up_and_defeat() -> void:
	var a := _arena()
	var p := a.seats[0].fighter
	var q := a.seats[1].fighter
	_fell(q)
	a.step(DT)
	check(a.result == "" and q.can_rise(), "einer gefallen: es geht weiter")
	for e in a.enemies:
		e.position = Vector3(0, 0, -12)
	p.position = q.position + Vector3(1, 0, 0)
	var team := a.players()
	var none: Array[SeFighter] = []
	var one: Array[SeFighter] = [p]
	for i in 40:
		a.rescue.step(one, team, DT)
	var half := a.rescue.share(q)
	check(half > 0.2 and not q.alive(), "Aufhelfen dauert")
	a.rescue.step(none, team, DT)
	check(a.rescue.share(q) < half, "losgelassen: Fortschritt sinkt")
	var up: SeFighter = null
	for i in 200:
		up = a.rescue.step(one, team, DT)
		if up != null:
			break
	check(up == q and q.alive() and q.iframes > 0.0, "steht wieder, kurz geschützt")
	check(absf(q.hp - q.max_hp * float(SeRescue.cfg()["helpLife"])) < 0.01, "mit einem Teil des Lebens")
	p.position = q.position + Vector3(6, 0, 0)
	_fell(q)
	check(a.rescue.near(p, team) == null, "zu weit weg")
	_fell(p)
	a.step(DT)
	check_eq(a.result, "lost", "beide gefallen: verloren")
	_free(a)


func test_beheaded_returns_after_round() -> void:
	var a := _arena()
	var q := a.seats[1].fighter
	q.sever(SeGore.HEAD)
	check(not q.alive() and not q.can_rise(), "ohne Kopf hilft niemand auf")
	_slay(a)
	a.step(DT)
	check_eq(a.phase, SeArena.BREATHER, "Runde trotzdem gewonnen")
	check(q.alive() and q.missing.is_empty() and q.bleed == 0.0, "kehrt heil zurück")
	check(absf(q.hp - q.max_hp * float(SeRescue.cfg()["returnLife"])) < 0.01, "mit halbem Leben")
	check(not q.weapon.is_fists(), "und einer Waffe")
	_free(a)


func test_gifts_for_both() -> void:
	var a := _arena()
	for f in a.players():
		f.hp = 50.0
	_slay(a)
	a.step(DT)
	for i in 400:
		a.step(DT)
		if a.phase == SeArena.FIGHT:
			break
	check_eq(a.phase, SeArena.FIGHT, "nächste Runde läuft")
	check_eq(a.run.index, 1, "Runde 2")
	check_eq(a.run.taken.size(), a.run.earned * 2, "beide bekommen gleich viele Gaben")
	_free(a)


func test_full_run_ends() -> void:
	var a := _arena(false)
	while a.result == "" and a.time < 400.0:
		a.step(DT)
	check(a.result in ["won", "lost"], "Durchlauf zu zweit endet (%s, Runde %d, %.0f s)" % [a.result, a.run.index + 1, a.time])
	_free(a)


func test_devices_are_separate() -> void:
	SeInput.setup()
	SeInput.setup(SeInput.KEYBOARD)
	SeInput.setup(0)
	SeInput.setup(1)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_J
	k.pressed = true
	check(k.is_action("light") and k.is_action("kb_light") and not k.is_action("pad0_light"), "Taste nur für die Tastatur")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_RIGHT_SHOULDER
	b.pressed = true
	b.device = 1
	check(b.is_action("light") and b.is_action("pad1_light"), "zweiter Controller gilt allein und auf seinem Platz")
	check(not b.is_action("pad0_light") and not b.is_action("kb_light"), "aber nicht für die anderen")
	check(SeInput.owns(1, b) and not SeInput.owns(0, b) and not SeInput.owns(SeInput.KEYBOARD, b) and SeInput.owns(SeInput.ANY, b), "Gerät erkannt")
