extends SeTestCase
## Packen im Spiel: Griff, Finisher je Waffe, Schlag aus dem Griff, Losreißen, Wurf in andere, Selbstspieler nutzt es.


func _arena(seed: int = 7) -> SeArena:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = seed
	a.start(false)
	return a


func _free(a: SeArena) -> void:
	for c in a.get_children():
		c.free()
	a.free()


## Ersten Gegner wankend direkt vor den Spieler stellen.
func _victim(a: SeArena, hp_ratio: float) -> SeFighter:
	var e := a.enemies[0]
	a.player.position = Vector3.ZERO
	a.player.facing = Vector3.FORWARD
	e.position = Vector3(0, 0, -1.0)
	e.hp = e.max_hp * hp_ratio
	e.stagger(1.0)
	for o in a.enemies.slice(1):
		o.position = Vector3(8, 0, 8)
	return e


func test_grab_needs_weak_enemy() -> void:
	var a := _arena()
	var e := a.enemies[0]
	a.player.position = Vector3.ZERO
	a.player.facing = Vector3.FORWARD
	e.position = Vector3(0, 0, -1.0)
	check(not a.seats[0].grab(), "gesunden Gegner nicht packen")
	e.stagger(1.0)
	check(a.seats[0].grab(), "wankenden Gegner packen")
	check_eq(a.player.state, SeFighter.GRAB, "Spieler hält")
	check_eq(e.state, SeFighter.HELD, "Gegner wird gehalten")
	check_eq(a.seats[0].grab_here(), "hold", "Hinweis: zuschlagen oder werfen")
	_free(a)


func test_finisher_by_weapon() -> void:
	for pair: Array in [["sword", SeGrab.BEHEAD], ["club", SeGrab.CRUSH], ["fists", SeGrab.NECK]]:
		var a := _arena()
		a.grabs.rng.seed = 1
		var e := _victim(a, 0.3)
		a.player.weapon = SeWeapon.fists() if pair[0] == "fists" else SeWeapon.new(String(pair[0]))
		check(a.seats[0].grab(), "%s: packen" % pair[0])
		check_eq(a.seats[0].grab_here(), "finish", "%s: Finisher möglich" % pair[0])
		check_eq(a.grabs.finish(a.player), "finisher", "%s: Finisher" % pair[0])
		check(not e.alive(), "%s: Gegner tot" % pair[0])
		check_eq(a.kills, 1, "%s: zählt als besiegt" % pair[0])
		if pair[1] == SeGrab.BEHEAD:
			check(e.missing.has(SeGore.HEAD), "Klinge: Kopf ab")
		elif pair[1] == SeGrab.CRUSH:
			check(e.broken.has(SeGore.HEAD), "Wucht: Schädel zertrümmert")
		check_eq(int(a.stats.get("finishers", 0)), 1, "%s: Finisher gezählt" % pair[0])
		_free(a)


func test_strike_while_holding() -> void:
	var a := _arena()
	var e := _victim(a, 0.9)
	check(a.seats[0].grab(), "wankend mit viel Leben: packen")
	var hp := e.hp
	check_eq(a.grabs.finish(a.player), "strike", "zu viel Leben: Schlag statt Finisher")
	check(e.hp < hp and e.alive(), "Schlag trifft")
	check_eq(e.state, SeFighter.HELD, "Griff hält")
	check_eq(a.grabs.finish(a.player), "", "kurze Pause zwischen Schlägen")
	_free(a)


func test_strong_enemy_breaks_free() -> void:
	var a := _arena()
	var e := _victim(a, 1.0)
	check(a.seats[0].grab(), "packen")
	var escaped := false
	for i in 600:
		a.step(1.0 / 60.0)
		if not a.grabs.is_held(e):
			escaped = true
			break
	check(escaped, "Gegner mit vollem Leben kommt los")
	check(e.state != SeFighter.HELD, "nicht mehr gehalten")
	check(a.player.state != SeFighter.GRAB, "Spieler hält nicht mehr")
	_free(a)


func test_throw_held_into_other() -> void:
	var a := _arena()
	var e := _victim(a, 0.9)
	var o := a.enemies[1]
	o.position = Vector3(0, 0, -3.0)
	var hp := o.hp
	check(a.seats[0].grab(), "packen")
	check(a.throw_item(a.player), "Gehaltenen werfen")
	for i in 60:
		a.step(1.0 / 60.0)
	check(o.hp < hp, "getroffener Gegner verliert Leben")
	check(e.position.z < -1.5, "Geworfener fliegt nach vorn")
	check(a.grabs.holding(a.player) == null, "Spieler hält nichts mehr")
	_free(a)


func test_bot_uses_grabs() -> void:
	var grabs := 0
	var finishers := 0
	for s in range(1, 9):
		var a := _arena(s)
		var t := 0.0
		while t < 240.0 and a.result == "":
			a.step(1.0 / 60.0)
			t += 1.0 / 60.0
		check(a.result != "", "Kampf %d endet" % s)
		grabs += int(a.stats.get("grabs", 0))
		finishers += int(a.stats.get("finishers", 0))
		_free(a)
	check(grabs > 0, "Selbstspieler packt (%d)" % grabs)
	check(finishers > 0, "Selbstspieler macht Finisher (%d)" % finishers)
