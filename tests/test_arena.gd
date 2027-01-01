extends SeTestCase
## Rauchtest ohne Fenster: Die Arena spielt sich selbst (Bot gegen 3 Gegner) mit festem Seed und muss sauber ausgehen.


func _run(seed: int, seconds: float = 240.0) -> SeArena:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = seed
	a.start(false)
	var t := 0.0
	while t < seconds and a.result == "":
		a.step(1.0 / 60.0)
		t += 1.0 / 60.0
	return a


func _free(a: SeArena) -> void:
	for c in a.get_children():
		c.free()
	a.free()


func test_fight_ends() -> void:
	var won := 0
	var lost := 0
	var gifts := 0
	var breaks := 0
	for s in range(1, 9):
		var a := _run(s)
		check(a.result != "", "Kampf %d endet (Zeit %.0f s)" % [s, a.time])
		if a.result == "won":
			won += 1
			check(a.alive_enemies().is_empty(), "Sieg heißt alle besiegt")
			check_eq(a.kills, 3, "drei Gegner")
		elif a.result == "lost":
			lost += 1
			check(not a.player.alive(), "Niederlage heißt Spieler liegt")
		gifts += int(a.stats["gifts"])
		breaks += int(a.stats["breaks"])
		for f in a.fighters():
			check(Vector3(f.position.x, 0, f.position.z).length() <= float(SeConfig.rules()["arenaRadius"]), "%s bleibt in der Arena" % f.name)
		_free(a)
	check(won > lost, "Selbstspieler gewinnt meistens (Siege %d, Niederlagen %d)" % [won, lost])
	check(gifts > 0, "die Menge wirft Waffen (%d)" % gifts)
	check(breaks > 0, "Waffen brechen (%d)" % breaks)


func test_dropped_weapons_get_used() -> void:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = 5
	a.start(false)
	var e := a.enemies[0]
	e.weapon = SeWeapon.fists()
	a._drop(SeWeapon.new("club"), e.position + Vector3(2, 0, 0))
	for i in 240:
		a.step(1.0 / 60.0)
	check_eq(e.weapon.id, "club", "Gegner ohne Waffe holt sich die Keule")
	a._drop(SeWeapon.new("sword", 5.0), a.player.position + Vector3(0.5, 0, 0))
	var old := a.player.weapon.id
	check(a.seats[0].try_pickup(), "Spieler hebt auf")
	check_eq(a.player.weapon.id, "sword", "neue Waffe in der Hand")
	check_eq(a.player.weapon.durability, 5.0, "abgenutzt bleibt abgenutzt")
	check(a.pickups.any(func(p: Dictionary) -> bool: return (p["weapon"] as SeWeapon).id == old), "alte Waffe liegt am Boden")
	_free(a)


func test_one_attacker_at_a_time() -> void:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = 9
	a.start(false)
	var worst := 0
	for i in 1200:
		a.step(1.0 / 60.0)
		var n := 0
		for e in a.alive_enemies():
			if e.acting() and e.attack_kind != "":
				n += 1
		worst = maxi(worst, n)
		if a.result != "":
			break
	check(worst <= 1, "höchstens ein Gegner greift gleichzeitig an (%d)" % worst)
	_free(a)


func test_fight_result_stays_final() -> void:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = 81
	a.start(false)
	var winner := a.enemies[0]
	winner.set_move(Vector3.RIGHT)
	winner.wounds.bleed = 50.0
	a.player.take_hit({"damage": 500.0, "stagger": 0.0, "knock": 1.0}, Vector3.ZERO)
	a.step(1.0 / 60.0)
	check_eq(a.result, "lost", "Niederlage")
	var final_time := a.time
	var final_hp := winner.hp
	var where := winner.position
	for i in 180:
		a.step(1.0 / 60.0)
	check_eq(a.time, final_time, "Uhr steht nach dem Kampf")
	check_eq(winner.hp, final_hp, "kein nachträglicher Schaden")
	check_eq(winner.position, where, "kein Weiterlaufen")
	check_eq(a.kills, 0, "keine nachträglichen Siege")
	_free(a)


## Unbewaffnet mit Schild neben einem liegenden Schild: früher tauschte er jedes Bild Schild gegen Schild und kämpfte nie wieder.
func test_unarmed_does_not_swap_shields_forever() -> void:
	var a := SeArena.new()
	a.seed_value = 5
	a.bots.append(func(_d: float) -> void: pass)
	a.start(false)
	a.field.trim(0)
	var e := a.enemies[0]
	e.weapon = SeWeapon.fists()
	e.shield = SeWeapon.new("shield")
	e.position = Vector3(3, 0, 0)
	a.player.position = Vector3(-3, 0, 0)
	a.field.drop(SeWeapon.new("shield"), Vector3(3.2, 0, 0))
	a.field.drop(SeWeapon.new("sword"), Vector3(5, 0, 0))
	var swaps := [0]
	a.field.taken.connect(func(p: Dictionary) -> void: swaps[0] += int((p["weapon"] as SeWeapon).id == "shield"))
	for i in 240:
		a.step(1.0 / 60.0)
	check_eq(swaps[0], 0, "kein Tausch Schild gegen Schild")
	check_eq(e.weapon.id, "sword", "holt sich das Schwert dahinter")
	_free(a)


func test_unarmed_fights_when_nothing_to_fetch() -> void:
	var a := SeArena.new()
	a.seed_value = 5
	a.bots.append(func(_d: float) -> void: pass)
	a.start(false)
	a.field.trim(0)
	for e in a.enemies:
		e.weapon = SeWeapon.fists()
	var swung := false
	for i in 900:
		a.field.trim(0)
		a.step(1.0 / 60.0)
		for e in a.enemies:
			swung = swung or e.state == SeFighter.WINDUP
	check(swung, "ohne Waffe in der Nähe kämpft er mit den Fäusten")
	_free(a)


func test_player_picks_weapon_before_second_shield() -> void:
	var a := SeArena.new()
	a.bots.append(func(_d: float) -> void: pass)
	a.start(false)
	a.field.trim(0)
	var p := a.player
	p.weapon = SeWeapon.fists()
	p.shield = SeWeapon.new("shield")
	a.field.drop(SeWeapon.new("shield"), p.position + Vector3(0.2, 0, 0))
	check_eq(a.seats[0].pickup_here(), "shield", "nur ein Schild da: Tausch bleibt möglich")
	a.field.drop(SeWeapon.new("sword"), p.position + Vector3(0.6, 0, 0))
	check_eq(a.seats[0].pickup_here(), "sword", "Waffe geht vor")
	check(a.seats[0].try_pickup() and p.weapon.id == "sword", "greift das Schwert")
	_free(a)
