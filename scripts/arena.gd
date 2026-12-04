class_name SeArena
extends Node3D
## Eine Arena, ein Kämpfer, drei Gegner (Kampf-Prototyp). Steuert Spieler und Gegner, wertet Treffer aus, verwaltet Waffen am
## Boden, die Gunst der Menge und das Ende. Alles Spielrelevante läuft in step(delta) – ohne Fenster testbar
## (tests/test_arena.gd). Bild, Ton, Kamera und HUD kommen nur dazu, wenn start(true) läuft.

const PICKUP_FLY := 0.9

@export var autoplay := false  # Spieler spielt sich selbst (Prüfbilder, Rauchtest)
var seed_value := 0
var rng := RandomNumberGenerator.new()
var visual := false
var player: SeFighter
var enemies: Array[SeFighter] = []
var pickups: Array[Dictionary] = []  # {weapon, pos, from, fly, node}
var throws: Array[Dictionary] = []  # fliegende Würfe {weapon, pos, vel, owner, node, crowd}
var stands := SeCrowdStage.new()  # Gunst der Menge (addons/se_crowd)
var crowd: SeCrowd:
	get:
		return stands.crowd
var buffer := SeInputBuffer.new()
var token_holder: SeFighter = null
var cooldowns: Dictionary = {}  # Gegner → Sekunden bis zum nächsten Angriff
var think: Dictionary = {}  # Gegner → {t, action, side}
var swung: Dictionary = {}  # Gegner → hat mit Token schon zugeschlagen
var lock: SeFighter = null
var result := ""  # "" | "won" | "lost"
var time := 0.0
var kills := 0
var stats := {"hits": 0, "taken": 0.0, "parries": 0, "breaks": 0, "gifts": 0, "dodges": 0, "severs": 0}
var message := ""
var message_t := 0.0
var cam: SeCameraRig
var hud: SeHud
var world: SeWorld
var fx: SeFx
var _seen_state: Dictionary = {}
var _down: Dictionary = {}  # gezählte besiegte Gegner
var _marker: MeshInstance3D
var _idle_t := 0.0
var _ended := false


func _ready() -> void:
	start(true)


func start(p_visual: bool) -> void:
	visual = p_visual
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	_wire()
	if visual:
		SeInput.setup()
		world = SeWorld.new()
		add_child(world)
		world.build()
		fx = SeFx.new()
		add_child(fx)
	_spawn()
	if visual:
		cam = SeCameraRig.new()
		add_child(cam)
		cam.target = player
		cam.position = player.position
		hud = SeHud.new()
		hud.arena = self
		add_child(hud)
		# Ziel-Marke: kleine Bronzespitze mit Tuschekontur
		_marker = MeshInstance3D.new()
		_marker.mesh = SeMesh.lathe(SeMesh.p([Vector2(0.0, 0.0), Vector2(0.1, 0.22), Vector2(0.12, 0.26), Vector2(0.0, 0.3)]), 4)
		_marker.material_override = SeLook.mat(Color("e8b04a"), 0.8, 2.0, true, 1.0)
		add_child(_marker)
		if not autoplay:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_log("start", "seed=%d" % rng.seed)


## Systeme einhängen und über Signale verbinden (die Arena selbst entscheidet nichts davon).
func _wire() -> void:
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
	var colors: Array[Color] = [Color("b8862e"), Color("4f5a2e"), Color("3a3632"), Color("8a5a2a")]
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
		cooldowns[e] = 0.5 + i * 0.6
		think[e] = {"t": 0.0, "action": SeBrain.CIRCLE, "side": 1.0 if i % 2 == 0 else -1.0}
	player.facing = Vector3.FORWARD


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
	if visual:
		step(delta)


func _process(delta: float) -> void:
	if not visual:
		return
	message_t = maxf(0.0, message_t - delta)
	if world != null:
		world.animate(crowd.mood(), time)
	if fx != null:
		fx.update_trails(delta, fighters())
		for f in fighters():
			var before: String = _seen_state.get(f, "")
			if f.state != before:
				if f.state == SeFighter.DODGE:
					fx.dust(f.position, 0.3)
				elif f.state == SeFighter.DEAD:
					fx.dust(f.position, 1.0)
				_seen_state[f] = f.state
	_marker.visible = lock != null and lock.alive()
	if _marker.visible:
		_marker.position = lock.position + Vector3(0, 2.4 + sin(time * 5.0) * 0.08, 0)
	if result != "" and Input.is_action_just_pressed("restart"):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()


func _unhandled_input(e: InputEvent) -> void:
	if not visual or autoplay:
		return
	if e.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


# --- Ablauf ------------------------------------------------------------------------

func step(delta: float) -> void:
	time += delta
	if result == "":
		stands.tick(delta)
		if autoplay or not visual:
			_bot_player(delta)
		else:
			_input_player(delta)
		_enemies(delta)
	for f in fighters():
		f.step(delta)
	for e in enemies:
		if e.bled_out:
			_enemy_down(e, "%s verblutet" % e.name, false)
	_separate()
	if result == "":
		_resolve_hits()
		_pickups(delta)
		_throws(delta)
		_check_end()
	_keep_lock()


## Spieler über Tastatur, Maus oder Controller.
func _input_player(delta: float) -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(mv.x, 0, mv.y).rotated(Vector3.UP, cam.yaw if cam != null else 0.0)
	for a: String in ["light", "heavy", "dodge"]:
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
	if Input.is_action_just_pressed("pickup"):
		try_pickup()
	if Input.is_action_just_pressed("throw"):
		throw_item(player)
	if Input.is_action_just_pressed("appeal"):
		appeal()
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
			if tp.distance_to(player.position) < float(SeConfig.rules()["pickupRange"]):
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
	if player.can_dodge() and buffer.take("dodge", time, w):
		if player.try_dodge(dir if dir != Vector3.ZERO else -player.facing):
			stats["dodges"] = int(stats["dodges"]) + 1
			for e in alive_enemies():
				if (e.state == SeFighter.WINDUP or e.state == SeFighter.ACTIVE) and e.position.distance_to(player.position) < 3.0:
					_crowd("dodge")
					break
			_sfx("swing")
		return
	player.set_block(block)
	if player.free_to_act():
		if player.state == SeFighter.BLOCK and player.shield != null and buffer.take("light", time, w):
			player.try_attack(SeCombat.BASH)
		elif player.state == SeFighter.IDLE and buffer.take("heavy", time, w):
			player.try_attack(SeCombat.HEAVY)
		elif player.state == SeFighter.IDLE and buffer.take("light", time, w):
			player.try_attack(SeCombat.LIGHT)


func toggle_lock() -> void:
	lock = null if lock != null else _nearest(player.position, alive_enemies())


func _keep_lock() -> void:
	if lock != null and not lock.alive():
		lock = _nearest(player.position, alive_enemies())
	if cam != null:
		cam.lock = lock


# --- Gegner ------------------------------------------------------------------------

func _enemies(delta: float) -> void:
	var ai: Dictionary = SeConfig.rules()["ai"]
	if token_holder != null and (not token_holder.alive() or (bool(swung.get(token_holder, false)) and token_holder.state == SeFighter.IDLE)):
		var cd: Array = ai["attackCooldown"]
		cooldowns[token_holder] = rng.randf_range(float(cd[0]), float(cd[1]))
		swung.erase(token_holder)
		token_holder = null
	for e in alive_enemies():
		cooldowns[e] = maxf(0.0, float(cooldowns.get(e, 0.0)) - delta)
	if token_holder == null:
		var best: SeFighter = null
		for e in alive_enemies():
			if float(cooldowns[e]) <= 0.0 and not e.weapon.is_fists() and (best == null or e.position.distance_to(player.position) < best.position.distance_to(player.position)):
				best = e
		token_holder = best
	for e in alive_enemies():
		_enemy(e, delta)


func _enemy(e: SeFighter, delta: float) -> void:
	var th: Dictionary = think[e]
	var to := player.position - e.position
	to.y = 0.0
	var dist := to.length()
	th["t"] = float(th["t"]) - delta
	if float(th["t"]) <= 0.0 or e == token_holder and String(th["action"]) in [SeBrain.CIRCLE, SeBrain.RETREAT]:
		var threatened := player.state == SeFighter.WINDUP and SeCombat.in_arc(player.position, player.facing, e.position, player.reach().x + 0.6, player.reach().y + 30.0)
		var p := _nearest_pickup(e.position, e)
		var s := {"dist": dist, "reach": e.reach().x, "has_token": e == token_holder, "ready": e.free_to_act(), "threatened": threatened,
			"has_shield": e.shield != null, "fists": e.weapon.is_fists(), "pickup_dist": pickups[p]["pos"].distance_to(e.position) if p >= 0 else INF}
		var tw: Dictionary = SeConfig.rules()["throw"]
		var rng_ai: Array = tw["aiRange"]
		if e.weapon.id in ["limb", "head"] and e.free_to_act() and dist > float(rng_ai[0]) and dist < float(rng_ai[1]) and rng.randf() < float(tw["aiChance"]):
			throw_item(e, player)
		th["action"] = SeBrain.decide(s, rng)
		th["t"] = 0.6 if th["action"] == SeBrain.BLOCK else 0.25
	var act := String(th["action"])
	e.face_target = to
	if act != SeBrain.BLOCK:
		e.set_block(false)
	match act:
		SeBrain.APPROACH:
			e.set_move(to.normalized() if dist > e.reach().x * 0.8 else Vector3.ZERO)
		SeBrain.CIRCLE:
			var side := float(th["side"])
			var tangent := to.normalized().cross(Vector3.UP) * side
			var radial := to.normalized() * clampf((dist - 4.5) * 0.5, -0.6, 0.6)
			e.set_move((tangent * 0.6 + radial).limit_length(0.7))
		SeBrain.RETREAT:
			e.set_move(-to.normalized() * 0.8)
		SeBrain.ATTACK, SeBrain.HEAVY:
			e.set_move(Vector3.ZERO)
			if e.try_attack(SeCombat.HEAVY if act == SeBrain.HEAVY else SeCombat.LIGHT):
				swung[e] = true
				th["t"] = 0.0
		SeBrain.BLOCK:
			e.set_move(Vector3.ZERO)
			e.set_block(true)
		SeBrain.FETCH:
			var p := _nearest_pickup(e.position, e)
			if p < 0:
				th["t"] = 0.0
				return
			var tp: Vector3 = pickups[p]["pos"]
			e.face_target = tp - e.position
			e.set_move((tp - e.position).normalized())
			if tp.distance_to(e.position) < 1.2:
				_take_pickup(e, p)
				th["t"] = 0.0


# --- Treffer -------------------------------------------------------------------------

func _resolve_hits() -> void:
	for a in fighters():
		if not a.alive() or a.state != SeFighter.ACTIVE:
			continue
		var targets: Array[SeFighter] = [player]
		if a == player:
			targets = alive_enemies()
		var rc := SeCombat.reach_of(a.weapon, a.attack_kind)
		for t in targets:
			if not t.alive() or t in a.swing_hits or t.iframes > 0.0:
				continue
			if SeCombat.in_arc(a.position, a.facing, t.position, rc.x + 0.35, rc.y):
				a.swing_hits.append(t)
				_hit(a, t)


func _hit(a: SeFighter, t: SeFighter) -> void:
	var used := a.weapon.id if a.attack_kind != SeCombat.BASH else "shield"
	var d := t.defense()
	d["front"] = t.block_front(a.position)
	var res := SeCombat.resolve(a.weapon, a.attack_kind, d)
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
	var heavy := a.attack_kind == SeCombat.HEAVY
	var died := t.take_hit(res, a.position)
	if t.helmet_broke:
		_helmet_broke(a, t)
	if res["parried"]:
		a.stagger(float(res["attacker_stagger"]))
	var broke_a := a.drop_broken()
	var broke_t := t.drop_broken()
	if fx != null:
		_hit_fx(a, t, res, broke_a, broke_t)
	var feel: Dictionary = SeConfig.rules()["feel"]
	_hitstop(float(feel["hitstopHeavy"]) if heavy or died else float(feel["hitstop"]))
	if a == player or t == player:
		_shake(float(feel["shakeHeavy"]) if heavy or died else float(feel["shake"]))
	_sfx("parry" if res["parried"] else ("block" if res["blocked"] else "hit"))
	if t == player and res["parried"]:
		stats["parries"] = int(stats["parries"]) + 1
		_crowd("parry")
		_say(tr("MSG_PARRY"))
	if a == player and not res["blocked"]:
		stats["hits"] = int(stats["hits"]) + 1
		_crowd("heavy" if heavy else "hit")
	if t == player and float(res["damage"]) > 0.0:
		stats["taken"] = float(stats["taken"]) + float(res["damage"])
		_crowd("hurt")
	for pair: Array in [[a, broke_a], [t, broke_t]]:
		var who: SeFighter = pair[0]
		for id: String in pair[1]:
			stats["breaks"] = int(stats["breaks"]) + 1
			_sfx("break")
			_log("break", "%s %s" % [who.name, id])
			if who == player:
				_say(tr("MSG_BROKE_OWN") % tr(String(SeWeapons.def(id)["name"])))
			elif a == player or t == player:
				_crowd("break")
	# Verletzung (Regeln in SeGore): Klinge trennt ab, Wucht bricht und zertrümmert
	if part != "":
		var kind := a.attack_kind if a.attack_kind != SeCombat.BASH else SeCombat.LIGHT
		var hurt := SeGore.trauma(used, kind, part, {"hp_ratio": t.hp / t.max_hp, "lethal": died, "look": t.look,
			"helmet": t.helmet, "broken": t.broken}, rng)
		match hurt:
			SeGore.SEVER:
				died = _sever(a, t, part) or died
			SeGore.BREAK:
				died = _fracture(a, t, part) or died
			SeGore.CRUSH:
				died = _crush(a, t) or died
	if a == player and used in ["limb", "head"] and not bool(res["blocked"]):
		_crowd("limbKill" if died else "limbHit")
	if died and t != player:
		_enemy_down(t, "%s %s" % [t.name, used], not broke_a.is_empty())
	elif died:
		_log("death", "%s" % a.name)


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


## Körperteil ab: Folgen am Kämpfer, gehaltene Waffen fallen, Arm/Bein fliegt und bleibt als Waffe liegen.
## Rückgabe: true, wenn der Treffer dadurch tödlich wurde.
func _sever(a: SeFighter, t: SeFighter, part: String) -> bool:
	var r := t.sever(part)
	if r.is_empty():
		return false
	var away := t.position - a.position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	for w: SeWeapon in r["dropped"]:
		_drop(w, t.position + away.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * 0.9)
	var node: Node3D = null
	if visual and t.body != null:
		var piece := t.body.detach(part)
		if piece != null:
			node = Node3D.new()
			node.add_child(piece)
			piece.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, -0.3)) if SeGore.is_limb(part) else Transform3D.IDENTITY
	if SeGore.is_limb(part):
		var land := t.position + away.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * rng.randf_range(1.4, 2.4)
		_drop(SeWeapon.new("limb"), land, t.position + Vector3(0, 1.2, 0), node, float(SeGore.cfg()["limbFly"]), 1.6)
	else:
		# Kopf rollt weg und liegt als Gegenstand im Sand (werfen, schwingen)
		if node != null:
			(node.get_child(0) as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.05, 0))
		_drop(SeWeapon.new("head"), t.position + away * rng.randf_range(1.5, 2.5), t.position + Vector3(0, 1.6, 0), node, 0.7, 1.2)
	if fx != null:
		fx.sever(t.position + Vector3(0, 1.3 if part.begins_with("arm") else (1.7 if part == "head" else 0.6), 0), away, t)
	stats["severs"] = int(stats.get("severs", 0)) + 1
	_log("sever", "%s %s" % [t.name, part])
	_sfx("break")
	if t == player:
		_crowd("lostLimb")
		_say(tr("MSG_LOST_" + part.to_upper()))
	else:
		_crowd("behead" if part == "head" else "sever")
		if a == player:
			_say(tr("MSG_SEVER_" + part.to_upper()))
	return bool(r["dead"])


## Wucht bricht Arm oder Bein: Gehaltenes fällt, Hinken; Knacken und Splitter. Rückgabe: tödlich (beide Hände nutzlos).
func _fracture(a: SeFighter, t: SeFighter, part: String) -> bool:
	var r := t.injure(part, SeGore.BREAK)
	_drop_all(r["dropped"], t, a)
	if fx != null:
		fx.bone(t.position + Vector3(0, 1.2 if part.begins_with("arm") else 0.5, 0))
	stats["fractures"] = int(stats.get("fractures", 0)) + 1
	_log("fracture", "%s %s" % [t.name, part])
	_sfx("break")
	if t == player:
		_crowd("lostLimb")
		_say(tr("MSG_BROKEN_OWN_" + part.left(3).to_upper()))
	else:
		_crowd("fracture")
		if a == player:
			_say(tr("MSG_FRACTURE"))
	return bool(r["dead"])


## Wucht zertrümmert den ungeschützten Kopf (nur tödlich oder bei wenig Leben, Helm muss weg sein).
func _crush(a: SeFighter, t: SeFighter) -> bool:
	var r := t.injure(SeGore.HEAD, SeGore.CRUSH)
	_drop_all(r["dropped"], t, a)
	if fx != null:
		fx.crush(t.position + Vector3(0, 1.7, 0), (t.position - a.position).normalized())
	stats["crushes"] = int(stats.get("crushes", 0)) + 1
	_log("crush", t.name)
	_sfx("break")
	_shake(0.8)
	if t != player:
		_crowd("crush")
		if a == player:
			_say(tr("MSG_CRUSH"))
	return bool(r["dead"]) or not t.alive()


func _helmet_broke(a: SeFighter, t: SeFighter) -> void:
	_log("helmet", t.name)
	_sfx("break")
	if fx != null:
		fx.shatter(t.position + Vector3(0, 1.75, 0), true)
	if t == player:
		_say(tr("MSG_HELMET_OWN"))
	elif a == player:
		_crowd("helmetBreak")
		_say(tr("MSG_HELMET"))


func _drop_all(items: Array, t: SeFighter, a: SeFighter) -> void:
	var away := t.position - a.position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	for w: SeWeapon in items:
		_drop(w, t.position + away.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * 0.9)


## Sichtbare Folgen eines Treffers (Spritzer, Funken, Splitter).
func _hit_fx(a: SeFighter, t: SeFighter, res: Dictionary, broke_a: Array[String], broke_t: Array[String]) -> void:
	var dir := t.position - a.position
	dir.y = 0.0
	dir = dir.normalized() + Vector3(0, 0.35, 0)
	var at := t.position + Vector3(0, 1.15, 0) - dir * 0.25
	if res["parried"] or res["blocked"]:
		if a.weapon.id == "club" and res["defender_item"] == "shield":
			fx.splinters(at, -dir)
		else:
			fx.sparks(at, -dir + Vector3(0, 0.5, 0), bool(res["parried"]))
	if float(res["damage"]) > 0.0:
		fx.blood(at, dir, float(res["damage"]) / 30.0)
	for pair: Array in [[a, broke_a], [t, broke_t]]:
		for id: String in pair[1]:
			fx.shatter((pair[0] as SeFighter).position + Vector3(0, 1.1, 0), id == "sword")


func _crowd(kind: String) -> void:
	stands.event(kind)


# --- Waffen am Boden und Geschenke der Menge -------------------------------------------

func _drop(w: SeWeapon, at: Vector3, from: Vector3 = Vector3.INF, node: Node3D = null, fly: float = PICKUP_FLY, arc: float = 4.0) -> void:
	if w == null or w.is_fists() or w.broken():
		return
	var at2 := _clamped(at)
	var p := {"weapon": w, "pos": at2, "from": from if from != Vector3.INF else at2, "fly": fly if from != Vector3.INF else 0.0,
		"fly_max": fly, "arc": arc, "node": null}
	if visual:
		p["node"] = node if node != null else _pickup_node(w.id)
		add_child(p["node"])
	pickups.append(p)


func _nearest_pickup(at: Vector3, who: SeFighter = null) -> int:
	var best := -1
	for i in pickups.size():
		if float(pickups[i]["fly"]) > 0.0:
			continue
		if who != null and not who.can_hold((pickups[i]["weapon"] as SeWeapon).id):
			continue
		if best < 0 or (pickups[i]["pos"] as Vector3).distance_to(at) < (pickups[best]["pos"] as Vector3).distance_to(at):
			best = i
	return best


## Spieler hebt die nächste Waffe auf (tauscht, die alte bleibt liegen).
func try_pickup() -> bool:
	var p := _nearest_pickup(player.position, player)
	if p < 0 or (pickups[p]["pos"] as Vector3).distance_to(player.position) > float(SeConfig.rules()["pickupRange"]):
		return false
	_take_pickup(player, p)
	_sfx("block")
	return true


func _take_pickup(f: SeFighter, i: int) -> void:
	var p: Dictionary = pickups[i]
	pickups.remove_at(i)
	if p["node"] != null:
		(p["node"] as Node3D).queue_free()
	var w: SeWeapon = p["weapon"]
	if w.def().has("heal"):
		f.hp = minf(f.max_hp, f.hp + float(w.def()["heal"]))  # Brot: sofort gegessen
		_log("heal", f.name)
		return
	var old := f.equip(w)
	if old != null:
		_drop(old, f.position + Vector3(0.5, 0, 0.5))


## Hilfe für die Oberfläche: Waffe in Reichweite des Spielers (oder "").
func pickup_here() -> String:
	var p := _nearest_pickup(player.position, player)
	if p < 0 or (pickups[p]["pos"] as Vector3).distance_to(player.position) > float(SeConfig.rules()["pickupRange"]):
		return ""
	return (pickups[p]["weapon"] as SeWeapon).id


func _pickups(delta: float) -> void:
	for p: Dictionary in pickups:
		if float(p["fly"]) > 0.0:
			p["fly"] = maxf(0.0, float(p["fly"]) - delta)
		var n: Node3D = p["node"]
		if n == null:
			continue
		var k := 1.0 - float(p["fly"]) / maxf(0.01, float(p.get("fly_max", PICKUP_FLY)))
		var pos: Vector3 = (p["from"] as Vector3).lerp(p["pos"], k)
		pos.y = 0.15 + sin(k * PI) * float(p.get("arc", 4.0)) if float(p["fly"]) > 0.0 else 0.15
		n.position = pos
		n.rotation.y += delta * (8.0 if float(p["fly"]) > 0.0 else 0.8)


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
	var tr_: Dictionary = SeConfig.rules()["throw"]
	var target := at_target
	if target == null and f == player and not into_crowd:
		if lock != null and lock.alive() and lock.position.distance_to(f.position) <= float(tr_["range"]):
			target = lock
		else:
			for e in alive_enemies():
				if SeCombat.in_arc(f.position, f.facing, e.position, float(tr_["range"]), float(tr_["arc"])) \
						and (target == null or e.position.distance_to(f.position) < target.position.distance_to(f.position)):
					target = e
	var w := f.throw_item()
	if w == null:
		return false
	var start := f.position + Vector3(0, 1.7, 0) + f.facing * 0.4
	var aim: Vector3
	if target != null:
		aim = target.position + Vector3(0, 1.1, 0)
	else:
		var dir := Vector3(f.facing.x, 0, f.facing.z).normalized()
		# Punkt in den Rängen hinter der Mauer, in Blickrichtung
		var r := float(SeConfig.rules()["arenaRadius"])
		var b := f.position.dot(dir)
		var c := f.position.length_squared() - pow(r + 3.0, 2)
		var tt := -b + sqrt(maxf(0.0, b * b - c))
		aim = f.position + dir * tt + Vector3(0, 5.5, 0)
	var flat := Vector3(aim.x - start.x, 0, aim.z - start.z)
	var g := float(tr_["gravity"])
	var time_ := maxf(0.25, flat.length() / float(tr_["speed"]))
	var vel := flat / time_
	vel.y = (aim.y - start.y) / time_ + 0.5 * g * time_
	var node: Node3D = null
	if visual:
		node = _pickup_node(w.id, false)
		add_child(node)
		node.position = start
	throws.append({"weapon": w, "pos": start, "vel": vel, "owner": f, "node": node, "crowd": target == null})
	_log("throw", "%s %s %s" % [f.name, w.id, target.name if target != null else "Menge"])
	_sfx("swing")
	return true


func _throws(delta: float) -> void:
	var tr_: Dictionary = SeConfig.rules()["throw"]
	var g := float(tr_["gravity"])
	var r := float(SeConfig.rules()["arenaRadius"])
	var done: Array[Dictionary] = []
	for p: Dictionary in throws:
		var pos: Vector3 = p["pos"]
		var vel: Vector3 = p["vel"]
		pos += vel * delta
		vel.y -= g * delta
		p["pos"] = pos
		p["vel"] = vel
		if p["node"] != null:
			(p["node"] as Node3D).position = pos
			(p["node"] as Node3D).rotate_object_local(Vector3.RIGHT, delta * 14.0)
		var owner: SeFighter = p["owner"]
		var w: SeWeapon = p["weapon"]
		var hit: SeFighter = null
		for t in fighters():
			if t == owner or not t.alive() or t.team == owner.team or t.iframes > 0.0:
				continue
			if Vector2(t.position.x - pos.x, t.position.z - pos.z).length() < float(tr_["hitRadius"]) and pos.y > 0.2 and pos.y < 2.1:
				hit = t
				break
		if hit != null:
			_throw_hit(owner, hit, w)
			_land(p, hit.position + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)))
			done.append(p)
		elif Vector2(pos.x, pos.z).length() > r + 0.6:
			if pos.y > 3.4:
				_into_crowd(owner, w)
				if p["node"] != null:
					(p["node"] as Node3D).queue_free()
			else:
				_land(p, Vector3(pos.x, 0, pos.z).normalized() * (r - 0.4))  # prallt an der Mauer ab
			done.append(p)
		elif pos.y <= 0.05:
			_land(p, Vector3(pos.x, 0, pos.z))
			done.append(p)
	for p in done:
		throws.erase(p)


func _land(p: Dictionary, at: Vector3) -> void:
	if p["node"] != null:
		(p["node"] as Node3D).queue_free()
	var w: SeWeapon = p["weapon"]
	w.wear(2.0)
	if w.broken():
		if fx != null:
			fx.shatter(at + Vector3(0, 0.3, 0), w.id == "sword")
		return
	_drop(w, at)


func _throw_hit(a: SeFighter, t: SeFighter, w: SeWeapon) -> void:
	var def := w.def()
	var blocked := t.state == SeFighter.BLOCK and t.block_front(a.position)
	var dmg := float(def.get("throwDmg", 6)) * (0.2 if blocked else 1.0)
	var res := {"damage": dmg, "stagger": 0.0 if blocked else float(def.get("throwStagger", 0.5)), "knock": 3.0}
	if blocked and t.shield != null:
		t.shield.wear(2.0)
	var died := t.take_hit(res, a.position)
	if fx != null:
		if blocked:
			fx.sparks(t.position + Vector3(0, 1.2, 0), Vector3.UP, false)
		elif dmg > 0.0:
			fx.blood(t.position + Vector3(0, 1.2, 0), (t.position - a.position).normalized(), dmg / 30.0)
	_sfx("block" if blocked else "hit")
	_hitstop(float(SeConfig.rules()["feel"]["hitstop"]))
	_log("throwhit", "%s %s %s" % [a.name, w.id, t.name])
	if a == player and not blocked:
		stats["hits"] = int(stats["hits"]) + 1
		_crowd("throwKill" if died else "throwHit")
	if t == player and dmg > 0.0:
		stats["taken"] = float(stats["taken"]) + dmg
		_crowd("hurt")
	var broke := t.drop_broken()
	if died and t != player:
		_enemy_down(t, "%s Wurf %s" % [t.name, w.id], not broke.is_empty())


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


func _pickup_node(id: String, ring_on: bool = true) -> Node3D:
	## Liegende Waffe im Stil der Figuren, mit goldenem Schimmerring darunter (nicht im Flug).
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
	var ring := SeMesh.ring(SeMesh.p([Vector2(0.55, 0.012), Vector2(0.7, 0.012)]), 32)
	SeMesh.inst(ring, SeLook.mat(Color("e8b04a"), 0.0, 0.0, true, 1.5), n)
	return n
