class_name SeArena
extends Node3D
## Eine Arena, ein Kämpfer, drei Gegner (Kampf-Prototyp). Steuert Spieler und Gegner, wertet Treffer aus, verwaltet Waffen am
## Boden, die Gunst der Menge und das Ende. Alles Spielrelevante läuft in step(delta) – ohne Fenster testbar
## (tests/test_arena.gd). Bild, Ton, Kamera und HUD kommen nur dazu, wenn start(true) läuft.

@export var autoplay := false  # Spieler spielt sich selbst (Prüfbilder, Rauchtest)
var seed_value := 0
var rng := RandomNumberGenerator.new()
var visual := false
var player: SeFighter
var enemies: Array[SeFighter] = []
var field := SePickups.new()  # Aufheben: was am Boden liegt (addons/se_pickup)
var pickups: Array[Dictionary]:  # {weapon, pos, from, fly, node}
	get:
		return field.items
var flight := SeThrows.new()  # Werfen (addons/se_throw)
var throws: Array[Dictionary]:  # fliegende Würfe {weapon, pos, vel, owner, node, crowd}
	get:
		return flight.items
var stands := SeCrowdStage.new()  # Gunst der Menge (addons/se_crowd)
var crowd: SeCrowd:
	get:
		return stands.crowd
var buffer := SeInputBuffer.new()
var director := SeEnemyDirector.new()  # Gegner-KI (Token, SeBrain), scripts/flow
var lock: SeFighter = null
var result := ""  # "" | "won" | "lost"
var time := 0.0
var kills := 0
var stats := {"hits": 0, "taken": 0.0, "parries": 0, "breaks": 0, "gifts": 0, "dodges": 0, "severs": 0}
var message := ""
var message_t := 0.0
var cam: SeCameraRig
var hud: SeHud
var view: SeArenaView  # Bild (nur mit Fenster)
var hits := SeHitFlow.new()  # Treffer und Verletzungen, scripts/flow
var grabs := SeGrabFlow.new()  # Packen, Finisher, Gegner werfen (addons/se_grab), scripts/flow
var _down: Dictionary = {}  # gezählte besiegte Gegner
var _idle_t := 0.0
var _ended := false
var end_time := 0.0
var entrance: SeEntrance
var score: SeScore
var pause_menu: SePauseMenu
var _stick_ready := true


func _ready() -> void:
	start(true)


func start(p_visual: bool) -> void:
	visual = p_visual
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	if visual and not autoplay and SeQuality.ensure_renderer(get_tree()):
		return
	if visual:
		SeInput.setup()
		view = SeArenaView.new()
		view.name = "Bild"
		view.arena = self
		add_child(view)
		view.build()
	_wire()
	_spawn()
	if visual:
		cam = SeCameraRig.new()
		add_child(cam)
		cam.target = player
		# Wand steht bei arenaRadius + 0.6 (SeWorld); Kamera bleibt eine Handbreit davor
		cam.bound = float(SeConfig.rules()["arenaRadius"]) + 0.15
		cam.position = player.position
		hud = SeHud.new()
		hud.arena = self
		add_child(hud)
		score = SeScore.new()
		score.arena = self
		add_child(score)
		pause_menu = SePauseMenu.new()
		pause_menu.arena = self
		add_child(pause_menu)
		for f in fighters():
			view.watch(f)
		if not autoplay and not SeEntrance.seen and get_tree().current_scene == self:
			_present()
		else:
			_begin()


func _present() -> void:
	hud.hide()
	cam.set_process(false)
	cam.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	entrance = SeEntrance.new()
	entrance.arena = self
	entrance.entered.connect(_begin)
	entrance.entered.connect(layer.queue_free)
	layer.add_child(entrance)


func _begin() -> void:
	entrance = null
	cam.make_current_cam()
	cam.set_process(true)
	cam.set_process_unhandled_input(true)
	hud.show()
	if not autoplay:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_log("start", "seed=%d" % rng.seed)


## Systeme einhängen und über Signale verbinden (die Arena selbst entscheidet nichts davon).
func _wire() -> void:
	field.name = "Boden"
	field.visual = visual
	field.bounds = _clamped
	if view != null:
		field.make_node = view.pickup_node
	add_child(field)
	flight.name = "Wuerfe"
	flight.visual = visual
	flight.rng = rng
	flight.radius = float(SeConfig.rules()["arenaRadius"])
	if view != null:
		flight.make_node = func(id: String) -> Node3D: return view.pickup_node(id, false)
	flight.targets = fighters
	flight.can_hit = func(owner: SeFighter, t: SeFighter) -> bool: return t.alive() and t.team != owner.team and t.iframes <= 0.0
	add_child(flight)
	flight.hit.connect(hits.throw_hit)
	flight.into_stands.connect(_into_crowd)
	flight.landed.connect(func(w: SeWeapon, at: Vector3) -> void: _drop(w, at))
	hits.name = "Treffer"
	hits.rng = rng
	add_child(hits)
	hits.crowd_event.connect(_crowd)
	hits.said.connect(_say)
	hits.sound.connect(_sfx)
	hits.logged.connect(_log)
	hits.counted.connect(func(key: String, amount: Variant) -> void: stats[key] = stats.get(key, 0) + amount)
	hits.hitstop.connect(_hitstop)
	hits.shake.connect(_shake)
	hits.drop_requested.connect(_drop)
	hits.downed.connect(_enemy_down)
	grabs.name = "Griffe"
	grabs.hits = hits
	grabs.rng = rng
	grabs.targets = fighters
	grabs.bounds = _clamped
	add_child(grabs)
	grabs.crowd_event.connect(_crowd)
	grabs.said.connect(_say)
	grabs.sound.connect(_sfx)
	grabs.logged.connect(_log)
	grabs.counted.connect(func(key: String, amount: Variant) -> void: stats[key] = stats.get(key, 0) + amount)
	grabs.hitstop.connect(_hitstop)
	grabs.shake.connect(_shake)
	grabs.downed.connect(_enemy_down)
	if view != null:
		view.listen(hits, flight)
	director.name = "Regie"
	director.rng = rng
	director.alive = alive_enemies
	director.field = field
	add_child(director)
	director.wants_throw.connect(func(e: SeFighter, t: SeFighter) -> void: throw_item(e, t))
	director.wants_pickup.connect(_take_pickup)
	stands.name = "Menge"
	stands.rng = rng
	add_child(stands)
	stands.cheered.connect(func() -> void: _sfx("cheer"))
	stands.appealed.connect(func(gift: String) -> void:
		_log("appeal", gift)
		_sfx("cheer"))
	stands.appeal_ignored.connect(func() -> void: _say(tr("MSG_APPEAL_NONE")))
	stands.gift_thrown.connect(_gift_drop)
	stands.caught.connect(func(_id: String, excited: bool) -> void:
		stats["crowdThrows"] = int(stats.get("crowdThrows", 0)) + 1
		_sfx("cheer")
		if excited:
			_say(tr("MSG_CROWD_CATCH")))


func _spawn() -> void:
	var r := SeConfig.rules()
	var pr: Dictionary = r["player"]
	player = SeFighter.new()
	player.name = "Spieler"
	add_child(player)
	player.visual = visual
	player.setup("player", float(pr["hp"]), float(pr["speed"]), String(pr["weapon"]), bool(pr["shield"]), SeLook.BLOOD_RED, "galea", SeLook.SKIN)
	player.position = Vector3(0, 0, 6)
	var er: Dictionary = r["enemy"]
	var ws: Array = er["weapons"]
	var colors: Array[Color] = [Color("c6943e"), Color("386a68"), Color("494369"), Color("8a5a2a")]
	var looks: Array[String] = ["murmillo", "secutor", "thraex"]
	var skins: Array[Color] = [SeLook.SKIN_DARK, Color("a87650"), Color("d9a47a")]
	for i in int(er["count"]):
		var e := SeFighter.new()
		e.name = "Gegner%d" % (i + 1)
		add_child(e)
		e.visual = visual
		e.setup("enemy", float(er["hp"]), float(er["speed"]), String(ws[i % ws.size()]), rng.randf() < float(er["shieldChance"]), colors[i % colors.size()], looks[i % looks.size()], skins[i % skins.size()])
		var a := lerpf(-0.6, 0.6, float(i) / maxf(1.0, float(er["count"]) - 1.0))
		e.position = Vector3(sin(a) * 6.0, 0, -cos(a) * 6.0)
		e.facing = (player.position - e.position).normalized()
		enemies.append(e)
		director.add(e, i)
	player.facing = Vector3.FORWARD
	director.player = player
	hits.player = player
	grabs.player = player


func fighters() -> Array[SeFighter]:
	var out: Array[SeFighter] = [player]
	out.append_array(enemies)
	return out


func alive_enemies() -> Array[SeFighter]:
	var out: Array[SeFighter] = []
	for e in enemies:
		if e.alive():
			out.append(e)
	return out


func _physics_process(delta: float) -> void:
	if visual and entrance == null:
		step(delta)


func _process(delta: float) -> void:
	if not visual or entrance != null:
		return
	message_t = maxf(0.0, message_t - delta)
	view.update(delta)
	if result != "":
		end_time += delta / maxf(Engine.time_scale, 0.05)
	# kurz warten, damit ein Knopfdruck aus dem Kampf (✕ = aufheben) nicht gleich neu startet
	if result != "" and end_time > 1.2 and Input.is_action_just_pressed("restart"):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _unhandled_input(e: InputEvent) -> void:
	if not visual or autoplay:
		return
	SeInput.note(e)
	if e.is_action_pressed("pause"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
	elif entrance != null:
		if e.is_action_pressed("ui_accept") or e.is_action_pressed("light"):
			entrance.begin()
			get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_F10 and view != null:
		var lv := (SeQuality.level() + 1) % SeQuality.NAMES.size()
		SeQuality.save(lv)
		view.world.set_quality(lv)
		_say(("Grafik: %s – ganz nach Neustart" if SeQuality.needs_restart(lv) else "Grafik: %s") % SeQuality.NAMES[lv])
	elif e is InputEventMouseButton and e.pressed and lock != null and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cycle_lock(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


# --- Ablauf ------------------------------------------------------------------------

func step(delta: float) -> void:
	if result != "":
		# Nur die letzte Pose ausspielen. Nach dem Gong dürfen Verbluten,
		# ein laufender Griff oder ein Wurf das Ergebnis nicht mehr ändern.
		for f in fighters():
			f.finish_pose(delta)
		return
	time += delta
	stands.tick(delta)
	if autoplay or not visual:
		_bot_player(delta)
	else:
		_input_player(delta)
	director.step(delta)
	for f in fighters():
		f.step(delta)
	grabs.step(delta)
	for e in enemies:
		if e.bled_out:
			_enemy_down(e, "%s verblutet" % e.name, false)
	_separate()
	hits.resolve(fighters(), alive_enemies())
	field.step(delta)
	flight.step(delta)
	_check_end()
	_keep_lock()


## Spieler über Tastatur, Maus oder Controller.
func _input_player(delta: float) -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	for a: String in ["light", "heavy", "dodge", "jump"]:
		if Input.is_action_just_pressed(a):
			buffer.press(a, time)
	if mv.length() > 0.1 or Input.is_anything_pressed():
		_idle_t = 0.0
	else:
		_idle_t += delta
		if _idle_t > 10.0 and _idle_t - delta <= 10.0:
			_log("idle", "")
	if Input.is_action_just_pressed("lock"):
		toggle_lock()
	var axis := Input.get_axis("cam_left", "cam_right")
	if absf(axis) < 0.3:
		_stick_ready = true
	elif absf(axis) > 0.7 and _stick_ready:
		_stick_ready = false
		if lock != null:
			cycle_lock(1 if axis > 0.0 else -1)
	if Input.is_action_just_pressed("pickup"):
		try_pickup()
	if Input.is_action_just_pressed("grab"):
		grab()
	if Input.is_action_just_pressed("throw"):
		throw_item(player)
	if Input.is_action_just_pressed("appeal"):
		appeal()
	var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, cam.move_yaw() if cam != null else 0.0)
	if Input.is_action_pressed("walk"):
		dir = dir.limit_length(float(SeConfig.rules()["movement"]["walkSpeed"]) / player.base_speed)
	_drive_player(dir, Input.is_action_pressed("block"))


## Selbstspieler: dieselben Regeln wie die Gegner, immer mit Token.
func _bot_player(_delta: float) -> void:
	var target := _nearest(player.position, alive_enemies())
	if target == null:
		player.set_move(Vector3.ZERO)
		return
	lock = target
	var to := target.position - player.position
	to.y = 0.0
	var threatened := false
	for e in alive_enemies():
		if e.state == SeFighter.WINDUP and e.position.distance_to(player.position) < 3.0:
			threatened = true
	# Packen: Schwache greift er, im Griff Finisher, sonst Schlag oder in andere werfen
	if grabs.holding(player) != null:
		player.set_move(Vector3.ZERO)
		var held := grabs.holding(player)
		if not SeGrab.can_finish(held.hp / held.max_hp) and alive_enemies().size() > 1 and rng.randf() < 0.02:
			throw_item(player)
		else:
			grabs.finish(player)
		return
	if grabs.grabbable(player, alive_enemies()) != null and rng.randf() < 0.4:
		grab()
		return
	# Showkämpfer: Menge anfeuern, wenn sie voll ist; Abgetrenntes in die Ränge oder auf Gegner werfen
	var near := to.length()
	if player.free_to_act() and near > 4.0:
		if crowd.can_gift() and crowd.appeal_cd <= 0.0:
			appeal()
			return
		if player.weapon.id in ["limb", "head"]:
			if player.weapon.id == "head" and near < 9.0:
				throw_item(player, target)
			else:
				throw_item(player, null, true)
			return
	# mit abgenutzter Waffe greift er ein abgetrenntes Glied in der Nähe (die Menge liebt das)
	var p := _nearest_pickup(player.position, player)
	var showy: bool = p >= 0 and (pickups[p]["weapon"] as SeWeapon).id == "limb" and player.weapon.ratio() < 0.6 		and player.weapon.id != "limb" and pickups[p]["pos"].distance_to(player.position) < 3.0
	if player.weapon.is_fists() or showy:
		if p >= 0 and pickups[p]["pos"].distance_to(player.position) < 6.0:
			var tp: Vector3 = pickups[p]["pos"]
			player.set_move((tp - player.position).normalized())
			if tp.distance_to(player.position) < float(SePickups.cfg()["range"]):
				try_pickup()
			return
	var block := false
	if threatened and player.shield != null and rng.randf() < 0.5:
		block = true
	elif threatened and rng.randf() < 0.1:
		buffer.press("dodge", time)
	elif to.length() <= player.reach().x and rng.randf() < 0.3:
		buffer.press("heavy" if rng.randf() < 0.2 else "light", time)
	var dir := to.normalized() if to.length() > player.reach().x * 0.8 else Vector3.ZERO
	_drive_player(dir, block)


func _drive_player(dir: Vector3, block: bool) -> void:
	var w := float(SeConfig.rules()["feel"]["inputBuffer"])
	player.set_move(dir)
	player.face_target = (lock.position - player.position) if lock != null and lock.alive() else Vector3.ZERO
	# Ohne Ziel bleibt der Schild zur Kamera-Blickrichtung ausgerichtet, auch beim Rückwärtsgehen.
	if player.face_target == Vector3.ZERO and block and cam != null:
		player.face_target = Vector3.FORWARD.rotated(Vector3.UP, cam.yaw)
	if player.can_dodge() and buffer.take("dodge", time, w):
		if player.try_dodge(dir if dir != Vector3.ZERO else -player.facing):
			stats["dodges"] = int(stats["dodges"]) + 1
			for e in alive_enemies():
				if (e.state == SeFighter.WINDUP or e.state == SeFighter.ACTIVE) and e.position.distance_to(player.position) < 3.0:
					_crowd("dodge")
					break
			_sfx("swing")
		return
	if player.can_jump() and buffer.take("jump", time, w) and player.try_jump():
		_log("jump", "")
		return
	player.set_block(block)
	if grabs.holding(player) != null:
		if buffer.take("light", time, w) or buffer.take("heavy", time, w):
			grabs.finish(player)
		return
	if player.free_to_act():
		if player.state == SeFighter.BLOCK and player.shield != null and buffer.take("light", time, w):
			player.try_attack(SeCombat.BASH)
		elif player.state == SeFighter.IDLE and buffer.take("heavy", time, w):
			player.try_attack(SeCombat.HEAVY)
		elif player.state == SeFighter.IDLE and buffer.take("light", time, w):
			player.try_attack(SeCombat.LIGHT)


func toggle_lock() -> void:
	lock = null if lock != null else _nearest(player.position, alive_enemies())
	_keep_lock()


## Nächstes Ziel in Blickrichtung links/rechts, am Ende des Kreises wieder von vorn.
func cycle_lock(direction: int) -> void:
	if lock == null or result != "":
		return
	var current := lock.position - player.position
	var best := INF
	var next := lock
	for e in alive_enemies():
		if e == lock:
			continue
		var angle := fposmod(-direction * current.signed_angle_to(e.position - player.position, Vector3.UP), TAU)
		if angle < best:
			best = angle
			next = e
	lock = next
	_keep_lock()


func _keep_lock() -> void:
	if lock != null and not lock.alive():
		lock = _nearest(player.position, alive_enemies())
	if cam != null:
		cam.lock = lock


## Gegner besiegt (Schlag oder verblutet): zählen, Menge, Waffen fallen.
func _enemy_down(t: SeFighter, detail: String, broke: bool) -> void:
	if _down.has(t):
		return
	_down[t] = true
	kills += 1
	_crowd("killBreak" if broke else "kill")
	_log("kill", detail)
	_drop(t.weapon, t.position + Vector3(0.6, 0, 0))
	if t.shield != null:
		_drop(t.shield, t.position + Vector3(-0.6, 0, 0.3))
	t.weapon = SeWeapon.fists()
	t.shield = null


func _crowd(kind: String) -> void:
	stands.event(kind)


# --- Waffen am Boden und Geschenke der Menge -------------------------------------------

func _drop(w: SeWeapon, at: Vector3, from: Vector3 = Vector3.INF, node: Node3D = null, fly: float = -1.0, arc: float = -1.0) -> void:
	field.drop(w, at, from, node, fly, arc)


func _nearest_pickup(at: Vector3, who: SeFighter = null) -> int:
	return field.nearest(at, who.can_hold if who != null else Callable())


## Spieler hebt die nächste Waffe auf (tauscht, die alte bleibt liegen).
func try_pickup() -> bool:
	if player.motion.air_time > 0.0 or result != "":
		return false
	var p := field.in_reach(player.position, player.can_hold)
	if p < 0:
		return false
	_take_pickup(player, p)
	_sfx("block")
	return true


func _take_pickup(f: SeFighter, i: int) -> void:
	var w := field.take(i)
	if SePickups.is_consumable(w):
		f.hp = minf(f.max_hp, f.hp + float(w.def()["heal"]))  # Brot: sofort gegessen
		_log("heal", f.name)
		return
	var old := f.equip(w)
	if old != null:
		_drop(old, f.position + Vector3(0.5, 0, 0.5))


## Hilfe für die Oberfläche: Waffe in Reichweite des Spielers (oder "").
func pickup_here() -> String:
	if player.motion.air_time > 0.0:
		return ""
	var p := field.in_reach(player.position, player.can_hold)
	return "" if p < 0 else field.weapon(p).id


## Spieler packt den nächsten Gegner, der wankt, schwer verletzt ist oder ein gebrochenes Bein hat (Regeln: SeGrab).
func grab() -> bool:
	if result != "":
		return false
	return grabs.try_grab(player, alive_enemies()) != null


## Hilfe für die Oberfläche: "" | "grab" (packen möglich) | "hold" (hält jemanden) | "finish" (Finisher möglich).
func grab_here() -> String:
	var held := grabs.holding(player)
	if held != null:
		return "finish" if SeGrab.can_finish(held.hp / held.max_hp) else "hold"
	return "grab" if grabs.grabbable(player, alive_enemies()) != null else ""


## Spieler feuert die Menge an (Regeln in SeCrowd.appeal): volle Gunst bringt eine Waffe und doppelte Gunst für kurze
## Zeit, halbwegs gute Laune vielleicht Brot. Die Pose macht kurz verwundbar.
func appeal() -> bool:
	if result != "" or not stands.can_appeal() or not player.appeal():
		return false
	stands.appeal()  # Signale: appealed → Ton/Protokoll, gift_thrown → _gift_drop, appeal_ignored → Meldung
	return true


## Etwas aus den Rängen in die Arena werfen (landet neben dem Spieler).
func _gift_drop(id: String) -> void:
	var off := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)).normalized() * 2.0
	var at := player.position + off
	var from := at.normalized() * (float(SeConfig.rules()["arenaRadius"]) + 2.0) if at.length() > 0.1 else Vector3(0, 0, 15)
	_drop(SeWeapon.new(id), at, from)
	stats["gifts"] = int(stats["gifts"]) + 1
	_say(tr("MSG_GIFT") % tr(String(SeWeapons.def(id)["name"])))
	_log("gift", id)


# --- Werfen -------------------------------------------------------------------------------

## Wurf: auf einen Gegner (Ziel fixiert oder vorn in Reichweite), sonst in die Ränge.
## Rückgabe: true, wenn etwas geworfen wurde.
func throw_item(f: SeFighter, at_target: SeFighter = null, into_crowd: bool = false) -> bool:
	var target: Node3D = at_target
	if target == null and f == player and not into_crowd:
		if lock != null and lock.alive() and lock.position.distance_to(f.position) <= float(SeThrows.cfg()["range"]):
			target = lock
		else:
			target = SeThrows.pick_target(f.position, f.facing, alive_enemies())
	if grabs.holding(f) != null:
		return grabs.throw_held(f)
	var w := f.throw_item()
	if w == null:
		return false
	flight.launch(w, f, f.facing, target)
	_log("throw", "%s %s %s" % [f.name, w.id, target.name if target != null else "Menge"])
	_sfx("swing")
	return true


## In die Ränge geworfen: die Menge fängt es, Abgetrenntes begeistert, manchmal fliegt etwas zurück.
func _into_crowd(owner: SeFighter, w: SeWeapon) -> void:
	_log("crowdthrow", "%s %s" % [owner.name, w.id])
	if owner != player:
		return
	stands.catch_item(w.id)  # Signale: caught → Zähler/Ton/Meldung, gift_thrown → _gift_drop


# --- Ordnung, Ende ---------------------------------------------------------------------

func _separate() -> void:
	var all := fighters()
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a := all[i]
			var b := all[j]
			if not a.alive() or not b.alive():
				continue
			var d := b.position - a.position
			d.y = 0.0
			var l := d.length()
			if l < 0.9:
				var push := (d.normalized() if l > 0.001 else Vector3.RIGHT) * (0.9 - l) * 0.5
				a.position -= push
				b.position += push
	for f in all:
		f.position = _clamped(f.position)


func _clamped(p: Vector3) -> Vector3:
	var r := float(SeConfig.rules()["arenaRadius"]) - 0.5
	var flat := Vector3(p.x, 0, p.z)
	return flat.limit_length(r)


func _check_end() -> void:
	if not player.alive():
		result = "lost"
	elif alive_enemies().is_empty():
		result = "won"
	if result != "" and not _ended:
		_ended = true
		player.set_move(Vector3.ZERO)
		_sfx("cheer")
		_log("end", "%s t=%.1f kills=%d hits=%d taken=%.0f parries=%d breaks=%d gifts=%d" % [result, time, kills,
			int(stats["hits"]), float(stats["taken"]), int(stats["parries"]), int(stats["breaks"]), int(stats["gifts"])])


func _nearest(at: Vector3, list: Array[SeFighter]) -> SeFighter:
	var best: SeFighter = null
	for f in list:
		if best == null or f.position.distance_to(at) < best.position.distance_to(at):
			best = f
	return best


# --- Bild und Ton (nur mit Fenster) ------------------------------------------------------

func _say(text: String) -> void:
	message = text
	message_t = 2.5


func _hitstop(t: float) -> void:
	if not visual or not is_inside_tree():
		return
	Engine.time_scale = 0.05
	get_tree().create_timer(t, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)


func _shake(amount: float) -> void:
	if cam != null:
		cam.add_trauma(amount)
	SeInput.rumble(amount * 0.6, amount, 0.12 + amount * 0.15)


func _sfx(id: String) -> void:
	if not visual or not is_inside_tree():
		return
	var s := get_node_or_null("/root/Sfx")
	if s != null:
		s.call("play", id)


func _log(event: String, detail: String) -> void:
	if not visual or not is_inside_tree():
		return
	var t := get_node_or_null("/root/Telemetry")
	if t != null:
		t.call("log_event", event, detail, time)
