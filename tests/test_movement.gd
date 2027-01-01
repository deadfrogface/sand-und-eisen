extends SeTestCase
## Bewegungsregeln bei festen Simulationsschritten und Zusammenspiel mit den Kampfzuständen.

const DT := 1.0 / 60.0


func _fighter() -> SeFighter:
	var f := SeFighter.new()
	f.visual = false
	f.setup("player", 100.0, 5.5, "sword", true, Color.WHITE)
	return f


func test_acceleration_braking_and_reversal() -> void:
	var f := _fighter()
	f.set_move(Vector3(1, 0, -1))
	f.step(DT)
	check(f.motion.velocity.length() > 0.0 and f.motion.velocity.length() < f.speed, "Antritt im ersten Schritt")
	for i in 12:
		f.step(DT)
	check_near(f.motion.velocity.length(), f.speed, "Diagonale nicht schneller", 0.001)
	f.set_move(Vector3.ZERO)
	f.step(DT)
	check(f.motion.velocity.length() < f.speed and f.motion.velocity.length() > 0.0, "nicht schlagartig stoppen")
	for i in 10:
		f.step(DT)
	check_eq(f.motion.velocity, Vector3.ZERO, "kein Driften")
	f.facing = Vector3.FORWARD
	f.set_move(Vector3.BACK)
	for i in 30:
		f.step(DT)
		check_near(f.facing.length(), 1.0, "Blickrichtung bleibt gültig", 0.001)
	check(f.facing.dot(Vector3.BACK) > 0.99, "exakte 180°-Wende")
	f.free()


func test_jump_without_invulnerability_or_double_jump() -> void:
	var f := _fighter()
	var landings: Array[bool] = []
	f.landed.connect(func() -> void: landings.append(true))
	f.set_move(Vector3.FORWARD)
	check(f.try_jump(), "Absprung")
	f.step(f.motion.jump_duration() * 0.5)
	check_near(f.motion.height, float(SeConfig.rules()["movement"]["jumpHeight"]), "Scheitel")
	check(f.position.z < -1.0 and f.position.y == 0.0, "Bodenprojektion bewegt sich mit")
	check(not f.try_jump() and not f.try_dodge(Vector3.LEFT), "kein Doppelsprung oder Ausweichen in der Luft")
	check(not f.try_attack("heavy"), "keine Aktion in der Luft")
	check_eq(f.iframes, 0.0, "Sprung ist keine zweite Ausweichrolle")
	f.take_hit({"damage": 8.0, "stagger": 0.1, "knock": 1.0}, Vector3.FORWARD * 2.0)
	f.step(0.12)
	check(f.hp < f.max_hp and not f.free_to_act(), "Treffer unterbricht, Flug endet erst am Boden")
	for i in 20:
		f.step(DT)
	check_eq(f.motion.height, 0.0, "landet auch nach Treffer")
	check_eq(landings.size(), 1, "ein Landekontakt")
	check(f.free_to_act(), "wieder handlungsfähig")
	f.injure("legR", SeGore.BREAK)
	f.step(2.0)
	check(not f.try_jump(), "kein Absprung mit gebrochenem Bein")
	f.free()


func test_jump_buffer_landing_and_guard() -> void:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = 5
	a.start(false)
	var p := a.player
	a.seats[0].buffer.press("jump", 0.0)
	a.seats[0].drive(Vector3.RIGHT, false)
	check_eq(p.state, SeFighter.JUMP, "Sprung aus Eingabepuffer")
	a._drop(SeWeapon.new("club"), p.position)
	check(not a.seats[0].try_pickup(), "kein Aufheben im Sprung")
	for i in 40:
		a.time += DT
		if i == 30:
			a.seats[0].buffer.press("heavy", a.time)
		a.seats[0].drive(Vector3.RIGHT, false)
		p.step(DT)
	check_eq(p.attack_kind, SeCombat.HEAVY, "Eingabe kurz vor Bodenberührung greift nach der Landung")
	check_eq(p.state, SeFighter.WINDUP, "nur ein Angriff")
	a.free()


func test_block_strafe_and_single_swing() -> void:
	var f := _fighter()
	f.face_target = Vector3.FORWARD
	f.set_block(true)
	f.set_move(Vector3.LEFT)
	for i in 20:
		f.step(DT)
		f.set_block(true)
	check(f.position.x < 0.0 and f.facing.dot(Vector3.FORWARD) > 0.99, "seitlich mit Deckung zum Ziel")
	check(f.block_age > 0.3, "Gehen erneuert das Parierfenster nicht")
	var swings: Array[String] = []
	f.swung.connect(func(kind: String) -> void: swings.append(kind))
	check(f.try_attack(SeCombat.BASH), "Schildstoß aus der Bewegung")
	for i in 42:
		f.step(DT)
	check_eq(swings, [SeCombat.BASH] as Array[String], "ein Kontaktzeitpunkt pro Angriff")
	f.free()


func test_target_cycle_and_reacquire() -> void:
	var a := SeArena.new()
	a.duel = true
	a.seed_value = 93
	a.start(false)
	a.player.position.z = -2.0
	a.seats[0].toggle_lock()
	check(a.seats[0].lock == a.enemies[1], "Mitte am nächsten")
	a.seats[0].cycle_lock(1)
	check(a.seats[0].lock == a.enemies[2], "nach rechts")
	a.seats[0].cycle_lock(-1)
	check(a.seats[0].lock == a.enemies[1], "nach links")
	a.seats[0].lock.take_hit({"damage": 500.0, "knock": 0.0, "stagger": 0.0}, Vector3.ZERO)
	a.seats[0].keep_lock()
	check(a.seats[0].lock != null and a.seats[0].lock.alive(), "ausgeschiedenes Ziel ersetzt")
	a.seats[0].lock = a.enemies[0]
	a.seats[0].cycle_lock(1)
	check(a.seats[0].lock == a.enemies[2], "kein besiegtes Ziel wählen")
	a.seats[0].toggle_lock()
	a.seats[0].cycle_lock(1)
	check(a.seats[0].lock == null, "unfixiert bleibt Kamera frei")
	a.free()


func test_music_loops() -> void:
	if not ResourceLoader.exists(SeScore.THEME) and not ResourceLoader.exists(SeScore.PULSE):
		check(true, "LFS fehlt")
		return
	for path: String in [SeScore.THEME, SeScore.PULSE]:
		var stream := load(path) as AudioStreamOggVorbis
		check(stream != null and stream.loop, "Musik als Schleife")
		check_near(stream.get_length(), 40.0, "16 Takte bei 96 bpm", 0.002)
