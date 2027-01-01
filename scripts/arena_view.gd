class_name SeArenaView
extends Node3D
## Bild der Arena (nur mit Fenster): Bauwerk und Publikum (SeWorld), Effekte (SeFx), Aussehen liegender
## und fliegender Gegenstände, abgetrennte Körperteile. Hört nur auf Signale der Abläufe und liest den Zustand –
## Regeln entscheidet hier nichts. Headless wird er nie gebaut.

var arena: SeArena
var world: SeWorld
var fx: SeFx
var _seen_state: Dictionary = {}
var _celebrated := false


func build() -> void:
	world = SeWorld.new()
	add_child(world)
	world.build()
	fx = SeFx.new()
	add_child(fx)
	fx.prewarm()


## Auf die Abläufe hören.
func listen(hits: SeHitFlow, flight: SeThrows) -> void:
	hits.detach_piece = detach_piece
	hits.struck.connect(_struck)
	hits.throw_struck.connect(func(a: SeFighter, t: SeFighter, blocked: bool, dmg: float) -> void:
		if blocked:
			fx.sparks(t.position + Vector3(0, 1.2, 0), Vector3.UP, false)
		elif dmg > 0.0:
			fx.blood(t.position + Vector3(0, 1.2, 0), (t.position - a.position).normalized(), dmg / 30.0))
	hits.severed.connect(func(t: SeFighter, part: String, away: Vector3) -> void:
		fx.sever(t.position + Vector3(0, 1.3 if part.begins_with("arm") else (1.7 if part == "head" else 0.6), 0), away, t))
	hits.fractured.connect(func(t: SeFighter, part: String) -> void:
		fx.bone(t.position + Vector3(0, 1.2 if part.begins_with("arm") else 0.5, 0)))
	hits.crushed.connect(func(a: SeFighter, t: SeFighter) -> void:
		fx.crush(t.position + Vector3(0, 1.7, 0), (t.position - a.position).normalized()))
	hits.helmet_shattered.connect(func(t: SeFighter) -> void: fx.shatter(t.position + Vector3(0, 1.75, 0), true))
	flight.shattered.connect(func(w: SeWeapon, at: Vector3) -> void: fx.shatter(at + Vector3(0, 0.3, 0), w.id == "sword"))


## Runden zeigen: Tore auf, Licht wird abendlich, Blüten nach dem Sieg.
func follow_run() -> void:
	arena.round_started.connect(func(_i: int) -> void:
		_seen_state.clear()
		fx.forget()
		world.open_gates()
		world.set_dusk(float(arena.run.now()["dusk"]), 3.0))
	arena.round_won.connect(func(_i: int, _fame: int) -> void:
		fx.petals()
		for s in arena.seats:
			s.cam.kick(7.0))
	if not arena.duel:
		world.open_gates()
		world.set_dusk(float(arena.run.now()["dusk"]), 0.0)


func update(delta: float) -> void:
	world.animate(arena.crowd.mood(), arena.time)
	if arena.result == "won" and not _celebrated:
		_celebrated = true
		fx.petals()
	fx.update_trails(delta, arena.fighters())
	for f in arena.fighters():
		var before: String = _seen_state.get(f, "")
		if f.state != before:
			if f.state == SeFighter.DODGE:
				fx.dust(f.position, 0.3)
			elif f.state == SeFighter.DEAD:
				fx.dust(f.position, 1.0)
			_seen_state[f] = f.state


## Sichtbare Folgen eines Treffers (Spritzer, Funken, Splitter).
func _struck(a: SeFighter, t: SeFighter, res: Dictionary, broke_a: Array[String], broke_t: Array[String]) -> void:
	var dir := t.position - a.position
	dir.y = 0.0
	dir = dir.normalized() + Vector3(0, 0.35, 0)
	var at := t.position + Vector3(0, 1.15, 0) - dir * 0.25
	if res["parried"] or res["blocked"]:
		if a.weapon.id == "club" and res["defender_item"] == "shield":
			fx.splinters(at, -dir)
		else:
			fx.sparks(at, -dir + Vector3(0, 0.5, 0), bool(res["parried"]))
	if a.attack_kind == SeCombat.HEAVY or a.finisher():
		for s in arena.seats:
			if s.fighter == a or s.fighter == t:
				s.cam.kick(3.5 if s.fighter == a else 2.0)
	if float(res["damage"]) > 0.0:
		fx.blood(at, dir, float(res["damage"]) / 30.0)
	for pair: Array in [[a, broke_a], [t, broke_t]]:
		for id: String in pair[1]:
			fx.shatter((pair[0] as SeFighter).position + Vector3(0, 1.1, 0), id == "sword")


## Echten Körperteil mit Rüstung vom Modell lösen (am Körper bleibt ein Stumpf); Rückgabe ein Knoten zum Liegenlassen.
func detach_piece(t: SeFighter, part: String) -> Node3D:
	if t.body == null:
		return null
	var piece := t.body.detach(part)
	if piece == null:
		return null
	var node := Node3D.new()
	node.add_child(piece)
	if SeGore.is_limb(part):
		piece.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, -0.3))
	else:
		piece.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.05, 0))  # Kopf rollt weg
	return node


## Liegende Waffe im Stil der Figuren, mit goldenem Schimmerring darunter (nicht im Flug).
func pickup_node(id: String, ring_on: bool = true) -> Node3D:
	var n := Node3D.new()
	var metal := SeLook.mat(SeLook.IRON, 0.9)
	var wood := SeLook.mat(SeLook.WOOD, 0.0)
	var leather := SeLook.mat(SeLook.LEATHER, 0.0)
	var g: Node3D
	if id == "shield":
		g = SeGear.shield(wood, SeLook.mat(SeLook.BRONZE, 0.85), SeLook.mat(SeLook.BLOOD_RED, 0.0))
		g.position.y = 0.04
	else:
		g = SeGear.weapon(id, metal, wood, leather)
		g.rotation_degrees = Vector3(0, 30, 90)
		g.position = Vector3(-0.4, 0.09, 0)
	n.add_child(g)
	if not ring_on:
		g.position = Vector3.ZERO
		return n
	var ring := SeMesh.ring(SeMesh.p([Vector2(0.6, 0.012), Vector2(0.64, 0.012)]), 32)
	SeMesh.inst(ring, SeLook.mat(Color("e8b04a"), 0.0, 0.0, true, 0.55), n)
	return n


## Physiksignale gehen auch bei mehreren Simulationsschritten pro Bild nicht verloren.
func watch(f: SeFighter) -> void:
	if SeHitFlow.ours(f):
		_steps(f)
		f.rebuilt.connect(func() -> void: _steps(f))
	f.landed.connect(func() -> void:
		fx.dust(f.position, 0.3)
		if SeHitFlow.ours(f):
			arena._sfx("land"))
	f.swung.connect(func(kind: String) -> void:
		arena._sfx("sweep" if kind == SeCombat.HEAVY else "swing"))


func _steps(f: SeFighter) -> void:
	if f.body is SeRig:
		(f.body as SeRig).step_contact.connect(func() -> void: arena._sfx("step"))
