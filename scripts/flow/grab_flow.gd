class_name SeGrabFlow
extends Node
## Packen-Ablauf (ohne Bild): Griffe halten, Losreißen, Finisher, Schlag aus dem Griff, Gegner werfen.
## Regeln und Werte: addons/se_grab (SeGrab, grab.json). Verletzungen gehen über SeHitFlow (sever, crush), damit
## Kopf, Helm, Ablegen und Bild genauso laufen wie bei Schlägen. Nach außen nur Signale; die Arena verdrahtet.

signal crowd_event(kind: String)
signal said(text: String, who: SeFighter)
signal sound(id: String)
signal logged(event: String, detail: String)
signal counted(key: String, amount: Variant)
signal hitstop(seconds: float)
signal shake(amount: float, who: SeFighter)  ## who: Spieler, dessen Bild wackelt.
signal downed(t: SeFighter, detail: String, broke: bool)
signal grabbed(a: SeFighter, t: SeFighter)
signal released(a: SeFighter, t: SeFighter, escaped: bool)
signal finished(a: SeFighter, t: SeFighter, kind: String)

var hits: SeHitFlow
var rng := RandomNumberGenerator.new()
## () -> Array[SeFighter]: alle Kämpfer (für Würfe in andere hinein).
var targets: Callable
## (Vector3) -> Vector3: Position in der Arena halten.
var bounds: Callable
var holds: Array[Dictionary] = []  # {a, t, strike_cd}
var flying: Array[Dictionary] = []  # {t, owner, vel, left, hit: Array}
var _cd: Dictionary = {}  # Halter → Sperre bis zum nächsten Griff


func holding(a: SeFighter) -> SeFighter:
	for h in holds:
		if h["a"] == a:
			return h["t"]
	return null


func is_held(t: SeFighter) -> bool:
	for h in holds:
		if h["t"] == t:
			return true
	return false


## Bester Gegner, den a gerade packen kann (oder null).
func grabbable(a: SeFighter, list: Array[SeFighter]) -> SeFighter:
	if float(_cd.get(a, 0.0)) > 0.0 or holding(a) != null or is_held(a):
		return null
	var info := {"pos": a.position, "facing": a.facing, "hands": int(a.wounds.effects()["hands"]), "free": a.free_to_act()}
	var best: SeFighter = null
	for t in list:
		if t == a or not t.alive() or t.team == a.team or is_held(t) or holding(t) != null:
			continue
		var eff := t.wounds.effects()
		var ti := {"pos": t.position, "alive": t.alive(), "staggered": t.state == SeFighter.STAGGER,
			"hp_ratio": t.hp / t.max_hp, "legs_broken": not bool(eff["dodge"])}
		if SeGrab.can_grab(info, ti) and (best == null or t.position.distance_to(a.position) < best.position.distance_to(a.position)):
			best = t
	return best


func try_grab(a: SeFighter, list: Array[SeFighter]) -> SeFighter:
	var t := grabbable(a, list)
	if t == null:
		return null
	var c := SeGrab.cfg()
	a.hold(float(c["holdTime"]))
	t.be_held(float(c["holdTime"]) + 0.5)
	holds.append({"a": a, "t": t, "strike_cd": 0.0})
	_place(a, t)
	grabbed.emit(a, t)
	sound.emit("block")
	logged.emit("grab", "%s %s" % [a.name, t.name])
	counted.emit("grabs", 1)
	if SeHitFlow.ours(a):
		said.emit(tr("MSG_GRAB"), a)
	return t


func step(delta: float) -> void:
	for k: SeFighter in _cd.keys():
		_cd[k] = maxf(0.0, float(_cd[k]) - delta)
	for h in holds.duplicate():
		var a: SeFighter = h["a"]
		var t: SeFighter = h["t"]
		h["strike_cd"] = maxf(0.0, float(h["strike_cd"]) - delta)
		if not t.alive() or not a.alive() or t.state != SeFighter.HELD or a.state != SeFighter.GRAB:
			_release(h, false)
			continue
		if rng.randf() < SeGrab.escape_chance(t.hp / t.max_hp, not bool(t.wounds.effects()["dodge"]), delta):
			_release(h, true)
			continue
		_place(a, t)
	for f in flying.duplicate():
		_fly(f, delta)


## Leicht/Schwer im Griff: Finisher, wenn der Gehaltene schwach genug ist, sonst ein Schlag (Griff bleibt).
## Rückgabe: "finisher", "strike" oder "".
func finish(a: SeFighter) -> String:
	var h := _hold_of(a)
	if h.is_empty():
		return ""
	var t: SeFighter = h["t"]
	var c := SeGrab.cfg()
	if not SeGrab.can_finish(t.hp / t.max_hp):
		if float(h["strike_cd"]) > 0.0:
			return ""
		h["strike_cd"] = float(c["strikeTime"])
		var died := t.take_hit({"damage": float(c["strikeDamage"]), "knock": 0.0, "stagger": 0.0}, a.position)
		hitstop.emit(float(SeConfig.rules()["feel"]["hitstop"]))
		sound.emit("hit")
		if SeHitFlow.ours(a):
			counted.emit("hits", 1)
			crowd_event.emit("hit")
		if died:
			_release(h, false)
			_down(a, t, "Griff")
		elif t.state == SeFighter.HELD:
			t.state_t = maxf(t.state_t, 0.3)
		return "strike"
	var kind := SeGrab.finisher(SeGore.profile(a.weapon.id), not t.missing.has(SeGore.HEAD))
	holds.erase(h)
	_cd[a] = float(c["cooldown"])
	match kind:
		SeGrab.BEHEAD:
			hits.sever(a, t, SeGore.HEAD)
		SeGrab.CRUSH:
			t.helmet = 0.0
			hits.crush(a, t)
	if t.alive():  # Genick (oder was die Verletzung übrig ließ)
		t.take_hit({"damage": t.hp, "knock": 0.0, "stagger": 0.0}, a.position)
	a.let_go(float(c["finisherTime"]))
	var feel: Dictionary = SeConfig.rules()["feel"]
	hitstop.emit(float(feel["hitstopHeavy"]))
	shake.emit(float(feel["shakeHeavy"]), a)
	sound.emit("break")
	counted.emit("finishers", 1)
	logged.emit("finisher", "%s %s %s" % [a.name, kind if kind != "" else SeGrab.NECK, t.name])
	finished.emit(a, t, kind)
	if SeHitFlow.ours(a):
		crowd_event.emit("finisher")
		said.emit(tr("MSG_FINISHER_" + (kind if kind != "" else SeGrab.NECK).to_upper()), a)
	_down(a, t, "Finisher")
	return "finisher"


## Gehaltenen nach vorn werfen: fliegt, trifft andere, landet und wankt lange.
func throw_held(a: SeFighter) -> bool:
	var h := _hold_of(a)
	if h.is_empty():
		return false
	var t: SeFighter = h["t"]
	var c := SeGrab.cfg()
	holds.erase(h)
	_cd[a] = float(c["cooldown"])
	a.let_go(float(c["strikeTime"]))
	var speed := float(c["throwSpeed"])
	var air := 0.45
	t.break_free(air + float(c["throwStagger"]))
	flying.append({"t": t, "owner": a, "vel": a.facing * speed, "left": air, "hit": []})
	sound.emit("swing")
	logged.emit("grabthrow", "%s %s" % [a.name, t.name])
	if SeHitFlow.ours(a):
		crowd_event.emit("grabThrow")
		said.emit(tr("MSG_GRAB_THROW"), a)
	released.emit(a, t, false)
	return true


func _fly(f: Dictionary, delta: float) -> void:
	var t: SeFighter = f["t"]
	var owner: SeFighter = f["owner"]
	var c := SeGrab.cfg()
	t.position += (f["vel"] as Vector3) * delta
	if bounds.is_valid():
		t.position = bounds.call(t.position)
	f["left"] = float(f["left"]) - delta
	var all: Array[SeFighter] = []
	if targets.is_valid():
		all = targets.call()
	for o in all:
		if o == t or o.team == owner.team or not o.alive() or o in f["hit"] or o.iframes > 0.0:
			continue
		if o.position.distance_to(t.position) <= float(c["throwRadius"]):
			(f["hit"] as Array).append(o)
			var died := o.take_hit({"damage": float(c["throwHitDamage"]), "knock": 3.0, "stagger": float(c["throwStagger"])}, t.position)
			sound.emit("hit")
			hitstop.emit(float(SeConfig.rules()["feel"]["hitstop"]))
			if SeHitFlow.ours(owner) and not SeHitFlow.ours(o):
				counted.emit("hits", 1)
				crowd_event.emit("grabThrowHit")
			if died and not SeHitFlow.ours(o):
				_down(owner, o, "Wurf")
	if float(f["left"]) <= 0.0:
		flying.erase(f)
		if t.alive():
			var died := t.take_hit({"damage": float(c["throwDamage"]), "knock": 0.0, "stagger": float(c["throwStagger"])}, owner.position)
			sound.emit("hit")
			if died and not SeHitFlow.ours(t):
				_down(owner, t, "Wurf")


func _release(h: Dictionary, escaped: bool) -> void:
	holds.erase(h)
	var a: SeFighter = h["a"]
	var t: SeFighter = h["t"]
	var c := SeGrab.cfg()
	_cd[a] = float(c["cooldown"])
	if escaped:
		a.let_go(0.0)
		a.stagger(float(c["escapedStagger"]))
		t.break_free(0.0)
		logged.emit("grabescape", t.name)
		if SeHitFlow.ours(a):
			said.emit(tr("MSG_GRAB_ESCAPE"), a)
	else:
		a.let_go(0.0)
		t.break_free(0.0)
	released.emit(a, t, escaped)


func _place(a: SeFighter, t: SeFighter) -> void:
	t.position = a.position + a.facing * float(SeGrab.cfg()["heldOffset"])
	if bounds.is_valid():
		t.position = bounds.call(t.position)
	t.facing = -a.facing
	t.rotation.y = atan2(-t.facing.x, -t.facing.z)


func _hold_of(a: SeFighter) -> Dictionary:
	for h in holds:
		if h["a"] == a:
			return h
	return {}


func _down(_a: SeFighter, t: SeFighter, how: String) -> void:
	if not SeHitFlow.ours(t):
		downed.emit(t, "%s %s" % [t.name, how], false)
