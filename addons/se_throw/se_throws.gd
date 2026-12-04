class_name SeThrows
extends Node3D
## Einstieg des Systems „Werfen“ (addons/se_throw): fliegende Würfe auf einer ballistischen Bahn – auf ein Ziel oder
## über die Mauer in die Ränge. Treffer, Landung und Fang meldet es über Signale; Schaden anwenden, Ablegen und die
## Menge macht das Spiel. Ziele und wer wen treffen darf kommen als Callables. Hängt an se_shared und se_weapons.

signal launched(item: Dictionary)  ## Ein Wurf fliegt los.
signal hit(owner: Node3D, target: Node3D, weapon: SeWeapon)  ## Ziel getroffen (danach landet der Gegenstand daneben).
signal into_stands(owner: Node3D, weapon: SeWeapon)  ## Über die Mauer in die Ränge geflogen.
signal landed(weapon: SeWeapon, at: Vector3)  ## Liegt jetzt am Boden (schon abgenutzt).
signal shattered(weapon: SeWeapon, at: Vector3)  ## Beim Aufprall zerbrochen.

const CONFIG := "res://addons/se_throw/throw.json"

## Einträge: {weapon, pos, vel, owner, node, crowd}
var items: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var visual := false
## Radius des Spielfelds (Mauer).
var radius := 13.0
## (id: String) -> Node3D: Aussehen im Flug (nur mit visual).
var make_node: Callable
## () -> Array: wer getroffen werden kann.
var targets: Callable
## (owner, target) -> bool: darf dieser Wurf dieses Ziel treffen (Team, lebt, unverwundbar …)?
var can_hit: Callable


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


## Nächstes Ziel vorn im Wurfbogen und in Reichweite (oder null).
static func pick_target(from: Vector3, facing: Vector3, candidates: Array) -> Node3D:
	var c := cfg()
	var best: Node3D = null
	for e: Node3D in candidates:
		if SeCombat.in_arc(from, facing, e.position, float(c["range"]), float(c["arc"])) \
				and (best == null or e.position.distance_to(from) < best.position.distance_to(from)):
			best = e
	return best


## Wurftreffer rechnen: blocked = Ziel blockt von vorn. Ergebnis: damage, stagger, knock, shield_wear.
static func resolve_hit(w: SeWeapon, blocked: bool) -> Dictionary:
	var c := cfg()
	var d := w.def()
	var dmg := float(d.get("throwDmg", c["defaultDmg"])) * (float(c["blockedFactor"]) if blocked else 1.0)
	return {"damage": dmg, "stagger": 0.0 if blocked else float(d.get("throwStagger", c["defaultStagger"])),
		"knock": float(c["knock"]), "shield_wear": float(c["shieldWear"]) if blocked else 0.0}


## Punkt in den Rängen hinter der Mauer, in Blickrichtung.
func aim_into_stands(from: Vector3, dir: Vector3) -> Vector3:
	var c := cfg()
	var b := from.dot(dir)
	var cc := from.length_squared() - pow(radius + float(c["standsBeyond"]), 2)
	var tt := -b + sqrt(maxf(0.0, b * b - cc))
	return from + dir * tt + Vector3(0, float(c["standsAimHeight"]), 0)


## Wurf starten: auf target (oder ohne Ziel in die Ränge).
func launch(w: SeWeapon, owner: Node3D, facing: Vector3, target: Node3D) -> Dictionary:
	var c := cfg()
	var start := owner.position + Vector3(0, float(c["startHeight"]), 0) + facing * float(c["startForward"])
	var aim: Vector3
	if target != null:
		aim = target.position + Vector3(0, float(c["aimHeight"]), 0)
	else:
		aim = aim_into_stands(owner.position, Vector3(facing.x, 0, facing.z).normalized())
	var flat := Vector3(aim.x - start.x, 0, aim.z - start.z)
	var g := float(c["gravity"])
	var time_ := maxf(float(c["minTime"]), flat.length() / float(c["speed"]))
	var vel := flat / time_
	vel.y = (aim.y - start.y) / time_ + 0.5 * g * time_
	var node: Node3D = null
	if visual:
		node = make_node.call(w.id)
		add_child(node)
		node.position = start
	var item := {"weapon": w, "pos": start, "vel": vel, "owner": owner, "node": node, "crowd": target == null}
	items.append(item)
	launched.emit(item)
	return item


func step(delta: float) -> void:
	var c := cfg()
	var g := float(c["gravity"])
	var hh: Array = c["hitHeight"]
	var spread := float(c["landSpread"])
	var done: Array[Dictionary] = []
	for p: Dictionary in items:
		var pos: Vector3 = p["pos"]
		var vel: Vector3 = p["vel"]
		pos += vel * delta
		vel.y -= g * delta
		p["pos"] = pos
		p["vel"] = vel
		if p["node"] != null:
			(p["node"] as Node3D).position = pos
			(p["node"] as Node3D).rotate_object_local(Vector3.RIGHT, delta * float(c["spin"]))
		var owner: Node3D = p["owner"]
		var w: SeWeapon = p["weapon"]
		var struck: Node3D = null
		for t: Node3D in targets.call():
			if t == owner or not bool(can_hit.call(owner, t)):
				continue
			if Vector2(t.position.x - pos.x, t.position.z - pos.z).length() < float(c["hitRadius"]) and pos.y > float(hh[0]) and pos.y < float(hh[1]):
				struck = t
				break
		if struck != null:
			hit.emit(owner, struck, w)
			_land(p, struck.position + Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread)))
			done.append(p)
		elif Vector2(pos.x, pos.z).length() > radius + float(c["standsOut"]):
			if pos.y > float(c["standsHeight"]):
				into_stands.emit(owner, w)
				if p["node"] != null:
					(p["node"] as Node3D).queue_free()
			else:
				_land(p, Vector3(pos.x, 0, pos.z).normalized() * (radius - float(c["wallBack"])))  # prallt an der Mauer ab
			done.append(p)
		elif pos.y <= float(c["groundHeight"]):
			_land(p, Vector3(pos.x, 0, pos.z))
			done.append(p)
	for p in done:
		items.erase(p)


func _land(p: Dictionary, at: Vector3) -> void:
	if p["node"] != null:
		(p["node"] as Node3D).queue_free()
	var w: SeWeapon = p["weapon"]
	w.wear(float(cfg()["landWear"]))
	if w.broken():
		shattered.emit(w, at)
		return
	landed.emit(w, at)
