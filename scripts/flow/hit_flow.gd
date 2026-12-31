class_name SeHitFlow
extends Node
## Treffer-Ablauf (ohne Bild): Schläge und Würfe auswerten (SeCombat, SeThrows), Abnutzung, Trefferort und Helm,
## Verletzungen (SeGore: abtrennen, brechen, zertrümmern) mit ihren Folgen. Alles, was daraus nach außen geht –
## Menge, Ton, Meldungen, Protokoll, Zähler, Ablegen, Besiegt, Bild –, meldet er über Signale; die Arena verdrahtet.

signal crowd_event(kind: String)  ## Ereignis für die Menge (crowd.json → gains).
signal said(text: String)  ## Meldung für den Spieler.
signal sound(id: String)
signal logged(event: String, detail: String)
signal counted(key: String, amount: Variant)  ## Statistik hochzählen.
signal hitstop(seconds: float)
signal shake(amount: float)
signal drop_requested(w: SeWeapon, at: Vector3, from: Vector3, node: Node3D, fly: float, arc: float)  ## Etwas fällt zu Boden.
signal downed(t: SeFighter, detail: String, broke: bool)  ## Gegner besiegt.
# Nur fürs Bild (SeArenaView):
signal struck(a: SeFighter, t: SeFighter, res: Dictionary, broke_a: Array[String], broke_t: Array[String])
signal throw_struck(a: SeFighter, t: SeFighter, blocked: bool, damage: float)
signal severed(t: SeFighter, part: String, away: Vector3)
signal fractured(t: SeFighter, part: String)
signal crushed(a: SeFighter, t: SeFighter)
signal helmet_shattered(t: SeFighter)

var player: SeFighter
var rng := RandomNumberGenerator.new()
## (t: SeFighter, part: String) -> Node3D: abgetrenntes Körperteil als Knoten (nur mit Bild, sonst null).
var detach_piece: Callable


## Alle aktiven Schläge prüfen (je Schwung einmal pro Ziel).
func resolve(all: Array[SeFighter], enemies: Array[SeFighter]) -> void:
	var slack := float(SeWeapons.cfg()["hitSlack"])
	for a in all:
		if not a.alive() or a.state != SeFighter.ACTIVE:
			continue
		var targets: Array[SeFighter] = [player]
		if a == player:
			targets = enemies
		var rc := SeCombat.reach_of(a.weapon, a.attack_kind)
		for t in targets:
			if not t.alive() or t in a.swing_hits or t.iframes > 0.0:
				continue
			if SeCombat.in_arc(a.position, a.facing, t.position, rc.x + slack, rc.y):
				a.swing_hits.append(t)
				hit(a, t)


func hit(a: SeFighter, t: SeFighter) -> void:
	var used := a.weapon.id if a.attack_kind != SeCombat.BASH else "shield"
	var d := t.defense()
	d["front"] = t.block_front(a.position)
	var res := SeCombat.resolve(a.weapon, a.attack_kind, d)
	res["damage"] = float(res["damage"]) * a.power
	if a.finisher():
		var fin: Dictionary = SeConfig.rules()["combo"]
		res["damage"] = float(res["damage"]) * float(fin["finisherPower"])
		res["knock"] = float(res["knock"]) * float(fin["finisherKnock"])
		res["stagger"] = float(res["stagger"]) * float(fin["finisherStagger"])
	# Trefferort: jeder echte Treffer trifft einen Körperteil; am Kopf fängt der Helm ab
	var part := ""
	if float(res["damage"]) > 0.0 and not bool(res["blocked"]):
		part = SeGore.pick_part(a.attack_kind if a.attack_kind != SeCombat.BASH else SeCombat.LIGHT, t.missing, rng)
		if part == SeGore.HEAD:
			res["damage"] = t.helmet_absorb(used, float(res["damage"]))
	if a.attack_kind == SeCombat.BASH and a.shield != null:
		a.shield.wear(float(res["attacker_wear"]))
	else:
		a.weapon.wear(float(res["attacker_wear"]))
	if res["defender_item"] == "shield" and t.shield != null:
		t.shield.wear(float(res["defender_wear"]))
	elif res["defender_item"] == "weapon":
		t.weapon.wear(float(res["defender_wear"]))
	var heavy := a.attack_kind == SeCombat.HEAVY or a.finisher()
	var died := t.take_hit(res, a.position)
	if t.helmet_broke:
		_helmet_broke(a, t)
	if res["parried"]:
		a.stagger(float(res["attacker_stagger"]))
	var broke_a := a.drop_broken()
	var broke_t := t.drop_broken()
	struck.emit(a, t, res, broke_a, broke_t)
	var feel: Dictionary = SeConfig.rules()["feel"]
	hitstop.emit(float(feel["hitstopHeavy"]) if heavy or died else float(feel["hitstop"]))
	if a == player or t == player:
		shake.emit(float(feel["shakeHeavy"]) if heavy or died else float(feel["shake"]))
	sound.emit("parry" if res["parried"] else ("block" if res["blocked"] else "hit"))
	if t == player and res["parried"]:
		counted.emit("parries", 1)
		crowd_event.emit("parry")
		said.emit(tr("MSG_PARRY"))
	if a == player and not res["blocked"]:
		counted.emit("hits", 1)
		crowd_event.emit("heavy" if heavy else "hit")
	if t == player and float(res["damage"]) > 0.0:
		counted.emit("taken", float(res["damage"]))
		crowd_event.emit("hurt")
	for pair: Array in [[a, broke_a], [t, broke_t]]:
		var who: SeFighter = pair[0]
		for id: String in pair[1]:
			counted.emit("breaks", 1)
			sound.emit("break")
			logged.emit("break", "%s %s" % [who.name, id])
			if who == player:
				said.emit(tr("MSG_BROKE_OWN") % tr(String(SeWeapons.def(id)["name"])))
			elif a == player or t == player:
				crowd_event.emit("break")
	# Verletzung (Regeln in SeGore): Klinge trennt ab, Wucht bricht und zertrümmert
	if part != "":
		var kind := a.attack_kind if a.attack_kind != SeCombat.BASH else SeCombat.LIGHT
		var hurt := SeGore.trauma(used, kind, part, {"hp_ratio": t.hp / t.max_hp, "lethal": died, "look": t.look,
			"helmet": t.helmet, "broken": t.broken}, rng)
		match hurt:
			SeGore.SEVER:
				died = sever(a, t, part) or died
			SeGore.BREAK:
				died = fracture(a, t, part) or died
			SeGore.CRUSH:
				died = crush(a, t) or died
	if a == player and used in ["limb", "head"] and not bool(res["blocked"]):
		crowd_event.emit("limbKill" if died else "limbHit")
	if died and t != player:
		downed.emit(t, "%s %s" % [t.name, used], not broke_a.is_empty())
	elif died:
		logged.emit("death", "%s" % a.name)


## Wurftreffer (Signal SeThrows.hit).
func throw_hit(a: SeFighter, t: SeFighter, w: SeWeapon) -> void:
	var blocked := t.state == SeFighter.BLOCK and t.block_front(a.position)
	var res := SeThrows.resolve_hit(w, blocked)
	var dmg := float(res["damage"]) * a.power
	res["damage"] = dmg
	if blocked and t.shield != null:
		t.shield.wear(float(res["shield_wear"]))
	var died := t.take_hit(res, a.position)
	throw_struck.emit(a, t, blocked, dmg)
	sound.emit("block" if blocked else "hit")
	hitstop.emit(float(SeConfig.rules()["feel"]["hitstop"]))
	logged.emit("throwhit", "%s %s %s" % [a.name, w.id, t.name])
	if a == player and not blocked:
		counted.emit("hits", 1)
		crowd_event.emit("throwKill" if died else "throwHit")
	if t == player and dmg > 0.0:
		counted.emit("taken", dmg)
		crowd_event.emit("hurt")
	var broke := t.drop_broken()
	if died and t != player:
		downed.emit(t, "%s Wurf %s" % [t.name, w.id], not broke.is_empty())


## Körperteil ab: Folgen am Kämpfer, gehaltene Waffen fallen, Arm/Bein fliegt und bleibt als Waffe liegen.
## Rückgabe: true, wenn der Treffer dadurch tödlich wurde.
func sever(a: SeFighter, t: SeFighter, part: String) -> bool:
	var r := t.sever(part)
	if r.is_empty():
		return false
	var away := _away(a, t)
	for w: SeWeapon in r["dropped"]:
		_drop(w, t.position + away.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * 0.9)
	var node: Node3D = detach_piece.call(t, part) if detach_piece.is_valid() else null
	if SeGore.is_limb(part):
		var land := t.position + away.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * rng.randf_range(1.4, 2.4)
		_drop(SeWeapon.new("limb"), land, t.position + Vector3(0, 1.2, 0), node, float(SeGore.cfg()["limbFly"]), 1.6)
	else:
		# Kopf rollt weg und liegt als Gegenstand im Sand (werfen, schwingen)
		_drop(SeWeapon.new("head"), t.position + away * rng.randf_range(1.5, 2.5), t.position + Vector3(0, 1.6, 0), node, 0.7, 1.2)
	severed.emit(t, part, away)
	counted.emit("severs", 1)
	logged.emit("sever", "%s %s" % [t.name, part])
	sound.emit("break")
	if t == player:
		crowd_event.emit("lostLimb")
		said.emit(tr("MSG_LOST_" + part.to_upper()))
	else:
		crowd_event.emit("behead" if part == "head" else "sever")
		if a == player:
			said.emit(tr("MSG_SEVER_" + part.to_upper()))
	return bool(r["dead"])


## Wucht bricht Arm oder Bein: Gehaltenes fällt, Hinken. Rückgabe: tödlich (beide Hände nutzlos).
func fracture(a: SeFighter, t: SeFighter, part: String) -> bool:
	var r := t.injure(part, SeGore.BREAK)
	_drop_all(r["dropped"], t, a)
	fractured.emit(t, part)
	counted.emit("fractures", 1)
	logged.emit("fracture", "%s %s" % [t.name, part])
	sound.emit("break")
	if t == player:
		crowd_event.emit("lostLimb")
		said.emit(tr("MSG_BROKEN_OWN_" + part.left(3).to_upper()))
	else:
		crowd_event.emit("fracture")
		if a == player:
			said.emit(tr("MSG_FRACTURE"))
	return bool(r["dead"])


## Wucht zertrümmert den ungeschützten Kopf (nur tödlich oder bei wenig Leben, Helm muss weg sein).
func crush(a: SeFighter, t: SeFighter) -> bool:
	var r := t.injure(SeGore.HEAD, SeGore.CRUSH)
	_drop_all(r["dropped"], t, a)
	crushed.emit(a, t)
	counted.emit("crushes", 1)
	logged.emit("crush", t.name)
	sound.emit("break")
	shake.emit(float(SeConfig.rules()["feel"]["shakeCrush"]))
	if t != player:
		crowd_event.emit("crush")
		if a == player:
			said.emit(tr("MSG_CRUSH"))
	return bool(r["dead"]) or not t.alive()


func _helmet_broke(a: SeFighter, t: SeFighter) -> void:
	logged.emit("helmet", t.name)
	sound.emit("break")
	helmet_shattered.emit(t)
	if t == player:
		said.emit(tr("MSG_HELMET_OWN"))
	elif a == player:
		crowd_event.emit("helmetBreak")
		said.emit(tr("MSG_HELMET"))


func _away(a: SeFighter, t: SeFighter) -> Vector3:
	var away := t.position - a.position
	away.y = 0.0
	return away.normalized() if away.length() > 0.01 else Vector3.FORWARD


func _drop_all(items: Array, t: SeFighter, a: SeFighter) -> void:
	var away := _away(a, t)
	for w: SeWeapon in items:
		_drop(w, t.position + away.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * 0.9)


func _drop(w: SeWeapon, at: Vector3, from: Vector3 = Vector3.INF, node: Node3D = null, fly: float = -1.0, arc: float = -1.0) -> void:
	drop_requested.emit(w, at, from, node, fly, arc)
