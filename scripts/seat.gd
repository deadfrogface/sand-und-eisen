class_name SeSeat
extends RefCounted
## Ein Platz am Spiel: ein Kämpfer mit eigenem Gerät, Eingabe-Puffer, Ziel und Kamera. Allein gibt es einen Platz, im
## Koop zwei (SeArena.seats). Hier steht, was ein Spieler tun kann; Regeln für alle entscheidet die Arena.

## Farben der Spieler in den Anzeigen (Koop)
const COLORS: Array[Color] = [Color("e0694f"), Color("9dc06f")]

var arena: SeArena
var index := 0
var device := SeInput.ANY
var fighter: SeFighter
var buffer := SeInputBuffer.new()
var lock: SeFighter = null
var cam: SeCameraRig
var helping := false  # hält gerade die Taste zum Aufhelfen
var message := ""
var message_t := 0.0
var _idle_t := 0.0
var _stick_ready := true


func _init(p_arena: SeArena, p_index: int, p_device: int = SeInput.ANY) -> void:
	arena = p_arena
	index = p_index
	device = p_device


## Hinweise mit Controller-Symbolen?
func uses_pad() -> bool:
	return SeInput.pad if device == SeInput.ANY else device >= 0


func partner() -> SeSeat:
	return arena.seats[1 - index] if arena.seats.size() > 1 else null


func say(text: String) -> void:
	message = text
	message_t = 2.5


## Vor einer Pause oder Auswahl: nichts Gepuffertes mitnehmen.
func rest() -> void:
	buffer.clear()
	helping = false
	if fighter.alive():
		fighter.set_move(Vector3.ZERO)
		fighter.set_block(false)


func has_bot() -> bool:
	return index < arena.bots.size()


## Ein Schritt: eigener Testspieler, Selbstspieler oder Eingabe.
func act(delta: float) -> void:
	helping = false
	if not fighter.alive():
		return
	if has_bot():
		arena.bots[index].call(delta)
	elif arena.autoplay or not arena.visual:
		auto(delta)
	else:
		input(delta)


## Spieler über Tastatur, Maus oder Controller.
func input(delta: float) -> void:
	var id := SeInput.prefix(device)
	var mv := Input.get_vector(id + "move_left", id + "move_right", id + "move_forward", id + "move_back")
	for a: String in ["light", "heavy", "dodge", "jump"]:
		if Input.is_action_just_pressed(id + a):
			buffer.press(a, arena.time)
	if mv.length() > 0.1 or Input.is_anything_pressed():
		_idle_t = 0.0
	else:
		_idle_t += delta
		if _idle_t > 10.0 and _idle_t - delta <= 10.0:
			arena._log("idle", "")
	if Input.is_action_just_pressed(id + "lock") and arena.phase == SeArena.FIGHT:
		toggle_lock()
	var axis := Input.get_axis(id + "cam_left", id + "cam_right")
	if absf(axis) < 0.3:
		_stick_ready = true
	elif absf(axis) > 0.7 and _stick_ready:
		_stick_ready = false
		if lock != null:
			cycle_lock(1 if axis > 0.0 else -1)
	if arena.rescue.near(fighter, arena.players()) != null:
		helping = Input.is_action_pressed(id + "pickup")
	elif Input.is_action_just_pressed(id + "pickup"):
		try_pickup()
	if Input.is_action_just_pressed(id + "grab"):
		grab()
	if Input.is_action_just_pressed(id + "throw"):
		arena.throw_item(fighter)
	if Input.is_action_just_pressed(id + "appeal"):
		appeal()
	var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, cam.move_yaw() if cam != null else 0.0)
	if Input.is_action_pressed(id + "walk"):
		dir = dir.limit_length(float(SeConfig.rules()["movement"]["walkSpeed"]) / fighter.base_speed)
	drive(dir, Input.is_action_pressed(id + "block"))


## Selbstspieler für Prüfbilder: dieselben Regeln wie die Gegner.
func auto(_delta: float) -> void:
	var target := arena.nearest(fighter.position, arena.alive_enemies())
	if target == null:
		fighter.set_move(Vector3.ZERO)
		return
	if arena.rescue.near(fighter, arena.players()) != null and arena.alive_enemies().all(
			func(e: SeFighter) -> bool: return e.position.distance_to(fighter.position) > 3.0):
		helping = true
		return
	lock = target
	var to := target.position - fighter.position
	to.y = 0.0
	var threatened := false
	for e in arena.alive_enemies():
		if e.state == SeFighter.WINDUP and e.position.distance_to(fighter.position) < 3.0:
			threatened = true
	# Packen: Schwache greift er, im Griff Finisher, sonst Schlag oder in andere werfen
	if arena.grabs.holding(fighter) != null:
		fighter.set_move(Vector3.ZERO)
		var held := arena.grabs.holding(fighter)
		if not SeGrab.can_finish(held.hp / held.max_hp) and arena.alive_enemies().size() > 1 and arena.rng.randf() < 0.02:
			arena.throw_item(fighter)
		else:
			arena.grabs.finish(fighter)
		return
	if arena.grabs.grabbable(fighter, arena.alive_enemies()) != null and arena.rng.randf() < 0.4:
		grab()
		return
	# Showkämpfer: Menge anfeuern, wenn sie voll ist; Abgetrenntes in die Ränge oder auf Gegner werfen
	var near := to.length()
	if fighter.free_to_act() and near > 4.0:
		if arena.crowd.can_gift() and arena.crowd.appeal_cd <= 0.0:
			appeal()
			return
		if fighter.weapon.id in ["limb", "head"]:
			if fighter.weapon.id == "head" and near < 9.0:
				arena.throw_item(fighter, target)
			else:
				arena.throw_item(fighter, null, true)
			return
	# mit abgenutzter Waffe greift er ein abgetrenntes Glied in der Nähe (die Menge liebt das)
	var p := arena.nearest_pickup(fighter.position, fighter)
	var showy: bool = p >= 0 and (arena.pickups[p]["weapon"] as SeWeapon).id == "limb" and fighter.weapon.ratio() < 0.6 \
		and fighter.weapon.id != "limb" and arena.pickups[p]["pos"].distance_to(fighter.position) < 3.0
	if fighter.weapon.is_fists() or showy:
		if p >= 0 and arena.pickups[p]["pos"].distance_to(fighter.position) < 6.0:
			var tp: Vector3 = arena.pickups[p]["pos"]
			fighter.set_move((tp - fighter.position).normalized())
			if tp.distance_to(fighter.position) < float(SePickups.cfg()["range"]):
				try_pickup()
			return
	var block := false
	if threatened and fighter.shield != null and arena.rng.randf() < 0.5:
		block = true
	elif threatened and arena.rng.randf() < 0.1:
		buffer.press("dodge", arena.time)
	elif to.length() <= fighter.reach().x and arena.rng.randf() < 0.3:
		buffer.press("heavy" if arena.rng.randf() < 0.2 else "light", arena.time)
	var dir := to.normalized() if to.length() > fighter.reach().x * 0.8 else Vector3.ZERO
	drive(dir, block)


## Wünsche eines Schritts umsetzen: laufen, blocken, gepufferte Schläge, Sprünge und Ausweichen.
func drive(dir: Vector3, block: bool) -> void:
	var w := float(SeConfig.rules()["feel"]["inputBuffer"])
	fighter.set_move(dir)
	var goal := aim(dir)
	fighter.face_target = (lock.position - fighter.position) if lock != null and lock.alive() else Vector3.ZERO
	# Ohne Ziel bleibt der Schild zur Kamera-Blickrichtung ausgerichtet, auch beim Rückwärtsgehen.
	if fighter.face_target == Vector3.ZERO and block and cam != null:
		fighter.face_target = Vector3.FORWARD.rotated(Vector3.UP, cam.yaw)
	if lock == null and goal != null and fighter.acting() and fighter.attack_kind in [SeCombat.LIGHT, SeCombat.HEAVY]:
		fighter.face_target = goal.position - fighter.position
	if fighter.can_dodge() and buffer.take("dodge", arena.time, w):
		if fighter.try_dodge(dir if dir != Vector3.ZERO else -fighter.facing):
			arena.stats["dodges"] = int(arena.stats["dodges"]) + 1
			for e in arena.alive_enemies():
				if (e.state == SeFighter.WINDUP or e.state == SeFighter.ACTIVE) and e.position.distance_to(fighter.position) < 3.0:
					arena._crowd("dodge")
					break
			arena._sfx("swing")
		return
	if fighter.can_jump() and buffer.take("jump", arena.time, w) and fighter.try_jump():
		arena._log("jump", "")
		return
	fighter.set_block(block)
	if arena.grabs.holding(fighter) != null:
		if buffer.take("light", arena.time, w) or buffer.take("heavy", arena.time, w):
			arena.grabs.finish(fighter)
		return
	var at := goal.position if goal != null else Vector3.INF
	if fighter.can_chain():
		if buffer.take("heavy", arena.time, w):
			fighter.try_attack(SeCombat.HEAVY, at)
		elif buffer.take("light", arena.time, w):
			fighter.try_attack(SeCombat.LIGHT, at)
	elif fighter.free_to_act():
		if fighter.state == SeFighter.BLOCK and fighter.shield != null and buffer.take("light", arena.time, w):
			fighter.try_attack(SeCombat.BASH)
		elif fighter.state == SeFighter.IDLE and buffer.take("heavy", arena.time, w):
			fighter.try_attack(SeCombat.HEAVY, at)
		elif fighter.state == SeFighter.IDLE and buffer.take("light", arena.time, w):
			fighter.try_attack(SeCombat.LIGHT, at)


## Zielhilfe: fixierter Gegner, sonst der nächste in Laufrichtung (ohne Eingabe: Blickrichtung).
func aim(dir: Vector3) -> SeFighter:
	if lock != null and lock.alive():
		return lock
	var a: Dictionary = SeConfig.rules()["aim"]
	var look := dir.normalized() if dir.length() > 0.2 else fighter.facing
	var best: SeFighter = null
	var best_score := INF
	for e in arena.alive_enemies():
		var to := e.position - fighter.position
		to.y = 0.0
		var d := to.length()
		if d > float(a["range"]) or d < 0.01:
			continue
		var off := rad_to_deg(look.angle_to(to / d))
		if off > float(a["angle"]):
			continue
		var score := d + off * 0.03
		if score < best_score:
			best_score = score
			best = e
	return best


func toggle_lock() -> void:
	lock = null if lock != null else arena.nearest(fighter.position, arena.alive_enemies())
	keep_lock()


## Nächstes Ziel in Blickrichtung links/rechts, am Ende des Kreises wieder von vorn.
func cycle_lock(direction: int) -> void:
	if lock == null or arena.result != "":
		return
	var current := lock.position - fighter.position
	var best := INF
	var next := lock
	for e in arena.alive_enemies():
		if e == lock:
			continue
		var angle := fposmod(-direction * current.signed_angle_to(e.position - fighter.position, Vector3.UP), TAU)
		if angle < best:
			best = angle
			next = e
	lock = next
	keep_lock()


func keep_lock() -> void:
	if lock != null and not lock.alive():
		lock = arena.nearest(fighter.position, arena.alive_enemies())
	if cam != null:
		cam.lock = lock


## Was in Greifweite liegt (oder -1): erst Brauchbares, sonst darf er auch Schild gegen Schild tauschen.
func _at_hand() -> int:
	var p := arena.field.in_reach(fighter.position, fighter.wants)
	return p if p >= 0 else arena.field.in_reach(fighter.position, fighter.can_hold)


## Spieler hebt die nächste Waffe auf (tauscht, die alte bleibt liegen).
func try_pickup() -> bool:
	if fighter.motion.air_time > 0.0 or arena.result != "":
		return false
	var p := _at_hand()
	if p < 0:
		return false
	arena._take_pickup(fighter, p)
	arena._sfx("block")
	return true


## Hilfe für die Oberfläche: Waffe in Reichweite des Spielers (oder "").
func pickup_here() -> String:
	if fighter.motion.air_time > 0.0:
		return ""
	var p := _at_hand()
	return "" if p < 0 else arena.field.weapon(p).id


## Spieler packt den nächsten Gegner, der wankt, schwer verletzt ist oder ein gebrochenes Bein hat (Regeln: SeGrab).
func grab() -> bool:
	if arena.result != "":
		return false
	return arena.grabs.try_grab(fighter, arena.alive_enemies()) != null


## Hilfe für die Oberfläche: "" | "grab" (packen möglich) | "hold" (hält jemanden) | "finish" (Finisher möglich).
func grab_here() -> String:
	var held := arena.grabs.holding(fighter)
	if held != null:
		return "finish" if SeGrab.can_finish(held.hp / held.max_hp) else "hold"
	return "grab" if arena.grabs.grabbable(fighter, arena.alive_enemies()) != null else ""


## Spieler feuert die Menge an (Regeln in SeCrowd.appeal): volle Gunst bringt eine Waffe und doppelte Gunst für kurze
## Zeit, halbwegs gute Laune vielleicht Brot. Die Pose macht kurz verwundbar.
func appeal() -> bool:
	if arena.result != "" or not arena.stands.can_appeal() or not fighter.appeal():
		return false
	arena.favorite = fighter
	arena.stands.appeal()  # Signale: appealed → Ton/Protokoll, gift_thrown → _gift_drop, appeal_ignored → Meldung
	return true
