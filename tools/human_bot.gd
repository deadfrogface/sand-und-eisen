class_name SeHumanBot
extends RefCounted
## Testspieler für Messungen: läuft auf den Nächsten zu, schlägt, sieht Ausholen erst nach der Reaktionszeit und
## blockt oder weicht dann nur manchmal aus. Bewusst kein guter Spieler.

var arena: SeArena
var react := 0.3
var index := 0  # Platz im Koop
var _seen: Dictionary = {}  # Gegner → [Zeit seit Ausholen, Entscheidung]
var _wait := 0.0
var _guard := 0.0


func _init(a: SeArena, p_react: float, p_index: int = 0) -> void:
	index = p_index
	arena = a
	react = p_react


func drive(delta: float) -> void:
	var seat := arena.seats[index]
	var p := seat.fighter
	var rng := arena.rng
	_wait -= delta
	_guard -= delta
	var foe := arena.nearest(p.position, arena.alive_enemies())
	if foe == null:
		p.set_move(Vector3.ZERO)
		return
	seat.lock = foe
	var close := foe.position.distance_to(p.position)
	if arena.coop and not seat.partner().fighter.alive() and seat.partner().fighter.can_rise() and close > 2.6:
		if arena.rescue.near(p, arena.players()) != null:
			seat.helping = true
		else:
			seat.drive((seat.partner().fighter.position - p.position).normalized(), false)
		return
	for e in arena.alive_enemies():
		if e.state != SeFighter.WINDUP or e.position.distance_to(p.position) > e.reach().x + 1.2:
			_seen.erase(e)
			continue
		if not _seen.has(e):
			_seen[e] = [0.0, rng.randf(), react * rng.randf_range(0.8, 1.35)]
		var s: Array = _seen[e]
		var before := float(s[0])
		s[0] = before + delta
		if before < float(s[2]) and float(s[0]) >= float(s[2]):
			if float(s[1]) < 0.5:
				_guard = 0.55
			elif float(s[1]) < 0.75:
				seat.buffer.press("dodge", arena.time)
	var to := foe.position - p.position
	to.y = 0.0
	var near := to.length() <= p.reach().x + 0.1
	if p.weapon.is_fists():
		var i := arena.nearest_pickup(p.position, p)
		if i >= 0 and arena.field.pos(i).distance_to(p.position) < 7.0:
			to = arena.field.pos(i) - p.position
			if to.length() < 1.2:
				seat.try_pickup()
			near = false
	if near and _wait <= 0.0 and _guard <= 0.0:
		seat.buffer.press("heavy" if rng.randf() < 0.15 else "light", arena.time)
		_wait = rng.randf_range(0.18, 0.5)
	seat.drive(Vector3.ZERO if near else to.normalized(), _guard > 0.0)
