class_name SeEnemyDirector
extends Node
## Gegner führen: Ziel (nächster lebender Spieler), Angriffs-Token (SeTokens, eine Gruppe je Spieler), Entscheidung je Gegner (SeBrain), Umsetzen in Bewegung und Angriffe.
## Aufheben und Werfen wünscht er sich über Signale; die Arena verdrahtet sie mit dem Boden und dem Wurf.

signal wants_throw(who: SeFighter, target: SeFighter)  ## Gegner will sein Glied/seinen Kopf werfen.
signal wants_pickup(who: SeFighter, index: int)  ## Gegner steht an einem Gegenstand und hebt ihn auf.

var players: Callable  ## () -> Array[SeFighter]: lebende Spieler
var alive: Callable  ## () -> Array[SeFighter]: lebende Gegner
var field: SePickups
var rng := RandomNumberGenerator.new()
var groups: Dictionary = {}  # Spieler → SeTokens (wer ihn angreift)
var gap := 0.0
var think: Dictionary = {}  # Gegner → {t, action, side, target}


## Gegner aufnehmen (order: Reihenfolge beim Einlaufen).
func add(e: SeFighter, order: int) -> void:
	var foe := _closest(e, players.call())
	_group(foe).add(e, order)
	think[e] = {"t": 0.0, "action": SeBrain.CIRCLE, "side": 1.0 if order % 2 == 0 else -1.0, "target": foe}


## Neue Runde: alte Gegner vergessen.
func reset(p_gap: float) -> void:
	groups.clear()
	gap = p_gap
	think.clear()


func step(delta: float) -> void:
	var foes: Array[SeFighter] = players.call()
	if foes.is_empty():
		return
	var list: Array[SeFighter] = alive.call()
	for e in list:
		_retarget(e, foes)
	for foe in foes:
		var tokens := _group(foe)
		var h := tokens.holder as SeFighter
		if h != null and (not h.alive() or (tokens.has_swung(h) and h.state == SeFighter.IDLE)):
			tokens.release(rng)
		var mine := list.filter(func(e: SeFighter) -> bool: return think[e]["target"] == foe)
		tokens.cool(mine, delta)
		if tokens.holder == null:
			tokens.grant(mine.filter(func(e: SeFighter) -> bool: return not e.weapon.is_fists() or not _can_fetch(e)),
				func(e: SeFighter) -> float: return e.position.distance_to(foe.position))
	for e: SeFighter in alive.call():
		_enemy(e, delta)


func _group(foe: SeFighter) -> SeTokens:
	if not groups.has(foe):
		groups[foe] = SeTokens.new()
		(groups[foe] as SeTokens).gap = gap
	return groups[foe]


func _closest(e: SeFighter, foes: Array[SeFighter]) -> SeFighter:
	var best := foes[0]
	for f in foes:
		if f.position.distance_to(e.position) < best.position.distance_to(e.position):
			best = f
	return best


## Ziel wechseln, wenn es gefallen ist oder ein anderer deutlich näher steht (nicht mitten im eigenen Angriff).
func _retarget(e: SeFighter, foes: Array[SeFighter]) -> void:
	var now: SeFighter = think[e]["target"]
	var best := _closest(e, foes)
	if best == now:
		return
	if now.alive() and (_group(now).holder == e
			or now.position.distance_to(e.position) - best.position.distance_to(e.position) < float(SeBrain.cfg()["steer"]["switchDist"])):
		return
	_group(best).join(e, _group(now).leave(e))
	think[e]["target"] = best


func _nearest(e: SeFighter) -> int:
	return field.nearest(e.position, e.wants)


## Liegt etwas Brauchbares nah genug? Sonst kämpft auch ein Unbewaffneter (mit den Fäusten).
func _can_fetch(e: SeFighter) -> bool:
	var p := _nearest(e)
	return p >= 0 and field.pos(p).distance_to(e.position) < float(SeBrain.cfg()["fetchRange"])


func _enemy(e: SeFighter, delta: float) -> void:
	var ai := SeBrain.cfg()
	var st: Dictionary = ai["steer"]
	var th: Dictionary = think[e]
	var foe: SeFighter = th["target"]
	var tokens := _group(foe)
	var to := foe.position - e.position
	to.y = 0.0
	var dist := to.length()
	var has_token := e == tokens.holder
	if has_token and e.can_chain() and int(th.get("chain", 0)) > 0 and dist < e.reach().x + 1.0:
		th["chain"] = int(th["chain"]) - 1
		e.try_attack(SeCombat.LIGHT, foe.position)
	th["t"] = float(th["t"]) - delta
	if float(th["t"]) <= 0.0 or has_token and String(th["action"]) in [SeBrain.CIRCLE, SeBrain.RETREAT]:
		# Reaktionszeit: ein Schlag gilt erst nach reaction Sekunden Ausholen als gesehen
		var seen := foe.state == SeFighter.WINDUP and foe.elapsed() >= float(st["reaction"])
		var threatened := seen and SeCombat.in_arc(foe.position, foe.facing, e.position,
			foe.reach().x + float(st["threatReach"]), foe.reach().y + float(st["threatArc"]))
		var p := _nearest(e)
		var s := {"dist": dist, "reach": e.reach().x, "has_token": has_token, "ready": e.free_to_act(), "threatened": threatened,
			"has_shield": e.shield != null, "guard": e.guard, "fists": e.weapon.is_fists(), "pickup_dist": field.pos(p).distance_to(e.position) if p >= 0 else INF}
		var tw := SeThrows.cfg()
		var rng_ai: Array = tw["aiRange"]
		if e.weapon.id in ["limb", "head"] and e.free_to_act() and dist > float(rng_ai[0]) and dist < float(rng_ai[1]) and rng.randf() < float(tw["aiChance"]):
			wants_throw.emit(e, foe)
		th["action"] = SeBrain.decide(s, rng)
		th["t"] = float(ai["blockHold"]) if th["action"] == SeBrain.BLOCK else float(ai["thinkTime"])
	var act := String(th["action"])
	e.face_target = to
	if act != SeBrain.BLOCK:
		e.set_block(false)
	match act:
		SeBrain.APPROACH:
			e.set_move(to.normalized() if dist > e.reach().x * float(st["approachStop"]) else Vector3.ZERO)
		SeBrain.CIRCLE:
			var side := float(th["side"])
			var tangent := to.normalized().cross(Vector3.UP) * side
			var lim := float(st["circleRadial"])
			var radial := to.normalized() * clampf((dist - float(st["circleDist"])) * float(st["circleGain"]), -lim, lim)
			e.set_move((tangent * float(st["circleTangent"]) + radial).limit_length(float(st["circleMax"])))
		SeBrain.RETREAT:
			e.set_move(-to.normalized() * float(st["retreat"]))
		SeBrain.ATTACK, SeBrain.HEAVY:
			e.set_move(Vector3.ZERO)
			if e.try_attack(SeCombat.HEAVY if act == SeBrain.HEAVY else SeCombat.LIGHT, foe.position):
				tokens.mark_swung(e)
				th["t"] = 0.0
				# Wie viele Schläge folgen, steht beim Ausholen fest
				th["chain"] = rng.randi_range(0, e.combo_max - 1)
		SeBrain.BLOCK:
			e.set_move(Vector3.ZERO)
			e.set_block(true)
		SeBrain.FETCH:
			var p := _nearest(e)
			if p < 0:
				th["t"] = 0.0
				return
			var tp := field.pos(p)
			e.face_target = tp - e.position
			e.set_move((tp - e.position).normalized())
			if tp.distance_to(e.position) < float(st["fetchReach"]):
				wants_pickup.emit(e, p)
				th["t"] = 0.0
