class_name SeArena
extends Node3D
## Eine Arena, ein oder zwei Spieler (SeSeat), Gegner in Runden. Führt den Ablauf: Treffer, Waffen am Boden, Gunst der
## Menge, Gaben und das Ende. Alles Spielrelevante läuft in step(delta) – ohne Fenster testbar
## (tests/test_arena.gd). Bild, Ton, Kamera und HUD kommen nur dazu, wenn start(true) läuft.

signal round_started(index: int)  ## Neue Gegner laufen ein.
signal round_won(index: int, fame: int)
signal gift_wanted(ids: Array[String], seat: SeSeat)  ## Dieser Spieler soll wählen (Antwort: take_gift).

const FIGHT := "fight"
const BREATHER := "breather"  # Runde geschafft: Luft holen, Waffen einsammeln
const GIFT := "gift"  # Auswahl der Gaben, Kampf steht

@export var duel := false  # ein einzelner Kampf aus rules.json (Tests, Prüfbilder) statt des Durchlaufs
@export var autoplay := false  # Spieler spielt sich selbst (Prüfbilder, Rauchtest)
@export var coop := false  # zu zweit; im Spiel gesetzt, sobald SeInput.party zwei Geräte hat
var bots: Array[Callable] = []  # (delta) -> void je Platz: eigener Testspieler (tools/human_bot.gd)
var seed_value := 0
var rng := RandomNumberGenerator.new()
var visual := false
var seats: Array[SeSeat] = []
var player: SeFighter:  # Kämpfer des ersten Spielers
	get:
		return seats[0].fighter if not seats.is_empty() else null
var cam: SeCameraRig:
	get:
		return seats[0].cam if not seats.is_empty() else null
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
var director := SeEnemyDirector.new()  # Gegner-KI (Token, SeBrain), scripts/flow
var run := SeRun.new()  # Runden, Gaben, Ruhm (scripts/flow)
var rescue := SeRescue.new()  # Aufhelfen im Koop (scripts/flow)
var chooser := 0  # Platz, der gerade Gaben wählt
var favorite: SeFighter  # wem die Menge das nächste Geschenk zuwirft
var gifts: SeGiftMenu
var _freeze := 0.0  # Trefferstopp, echte Sekunden
var _slow := 0.0  # Zeitlupe nach dem letzten Gegner, echte Sekunden
var phase := FIGHT
var phase_t := 0.0
var new_best := false
var result := ""  # "" | "won" | "lost"
var time := 0.0
var kills := 0
var stats := {"hits": 0, "taken": 0.0, "parries": 0, "breaks": 0, "gifts": 0, "dodges": 0, "severs": 0}
var message := ""
var message_t := 0.0
var split: SeSplitView  # geteiltes Bild (nur Koop mit Fenster)
var hud: SeHud
var view: SeArenaView  # Bild (nur mit Fenster)
var hits := SeHitFlow.new()  # Treffer und Verletzungen, scripts/flow
var grabs := SeGrabFlow.new()  # Packen, Finisher, Gegner werfen (addons/se_grab), scripts/flow
var _down: Dictionary = {}  # gezählte besiegte Gegner
var _ended := false
var end_time := 0.0
var entrance: SeEntrance
var score: SeScore
var pause_menu: SePauseMenu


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
		coop = coop or SeInput.party.size() == 2
		view = SeArenaView.new()
		view.name = "Bild"
		view.arena = self
		add_child(view)
		view.build()
	_wire()
	_seat()
	if coop:
		_seat()
	run.coop = coop
	if duel:
		_spawn_duel()
	else:
		_spawn_round()
	if visual:
		hud = SeHud.new()
		hud.arena = self
		add_child(hud)
		_mount()
		gifts = SeGiftMenu.new()
		gifts.ui_theme = hud.ui_theme
		add_child(gifts)
		gift_wanted.connect(func(ids: Array[String], seat: SeSeat) -> void: gifts.open(ids, run.picks, seat, coop))
		gifts.chosen.connect(_gift_chosen)
		score = SeScore.new()
		score.arena = self
		add_child(score)
		pause_menu = SePauseMenu.new()
		pause_menu.arena = self
		add_child(pause_menu)
		Input.joy_connection_changed.connect(_joy_changed)
		for f in fighters():
			view.watch(f)
		view.follow_run()
		if not autoplay and not SeEntrance.seen and get_tree().current_scene == self:
			_present()
		else:
			_begin()


## Kameras und Anzeigen für alle Plätze: allein im Hauptbild, zu zweit je Spieler eine Bildhälfte.
func _mount() -> void:
	if coop and split == null:
		split = SeSplitView.new()
		add_child(split)
		split.build(get_world_3d())
	for s in seats:
		if s.cam == null:
			s.cam = SeCameraRig.new()
			s.cam.device = s.device
			s.cam.target = s.fighter
			# Wand steht bei arenaRadius + 0.6 (SeWorld); Kamera bleibt eine Handbreit davor
			s.cam.bound = float(SeConfig.rules()["arenaRadius"]) + 0.15
			s.cam.position = s.fighter.position
		if s.cam.get_parent() != null:
			s.cam.get_parent().remove_child(s.cam)
		(split.port(s.index) if split != null else self as Node).add_child(s.cam)
	hud.arrange()


## Zweiter Spieler steigt am Titel ein: Platz, Bildhälfte und die Runde mit mehr Gegnern.
func _join() -> void:
	coop = true
	run.coop = true
	seats[0].device = SeInput.party[0]
	SeInput.setup(seats[0].device)
	seats[0].cam.device = seats[0].device
	seats[0].fighter.position = _start_at(0)
	seats[0].cam.position = seats[0].fighter.position
	view.watch(_seat().fighter)
	_spawn_round()
	_mount()


func _present() -> void:
	hud.hide()
	cam.set_process(false)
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
	if SeInput.party.size() == 2 and not coop:
		_join()
	for s in seats:
		s.cam.make_current_cam()
		s.cam.set_process(true)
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
	director.players = living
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
	stands.appeal_ignored.connect(func() -> void: _say(tr("MSG_APPEAL_NONE"), favorite))
	stands.gift_thrown.connect(_gift_drop)
	stands.caught.connect(func(_id: String, excited: bool) -> void:
		stats["crowdThrows"] = int(stats.get("crowdThrows", 0)) + 1
		_sfx("cheer")
		if excited:
			_say(tr("MSG_CROWD_CATCH"), favorite))


## Nächsten Platz mit seinem Kämpfer anlegen.
func _seat() -> SeSeat:
	var i := seats.size()
	var device := SeInput.party[i] if coop and SeInput.party.size() == 2 else SeInput.ANY
	if device != SeInput.ANY:
		SeInput.setup(device)
	var s := SeSeat.new(self, i, device)
	var pr: Dictionary = SeConfig.rules()["player"]
	var f := SeFighter.new()
	f.name = "Spieler" if i == 0 else "Spieler%d" % (i + 1)
	add_child(f)
	f.visual = visual
	f.setup("player", float(pr["hp"]), float(pr["speed"]), String(pr["weapon"]), bool(pr["shield"]),
		[SeLook.BLOOD_RED, SeLook.LAUREL][i] as Color, "galea", [SeLook.SKIN, SeLook.SKIN_DARK][i] as Color)
	f.configure(pr)
	f.position = _start_at(i)
	f.facing = Vector3.FORWARD
	s.fighter = f
	seats.append(s)
	return s


func _start_at(i: int) -> Vector3:
	return Vector3((-1.3 if i == 0 else 1.3) if coop else 0.0, 0, 6)


func _spawn_duel() -> void:
	var er: Dictionary = SeConfig.rules()["enemy"]
	var ws: Array = er["weapons"]
	var colors: Array[Color] = [Color("c6943e"), Color("386a68"), Color("494369"), Color("8a5a2a")]
	var looks: Array[String] = ["murmillo", "secutor", "thraex"]
	var skins: Array[Color] = [SeLook.SKIN_DARK, Color("a87650"), Color("d9a47a")]
	for i in int(er["count"]):
		var a := lerpf(-0.6, 0.6, float(i) / maxf(1.0, float(er["count"]) - 1.0))
		_spawn_foe(er, String(ws[i % ws.size()]), rng.randf() < float(er["shieldChance"]), looks[i % looks.size()],
			colors[i % colors.size()], skins[i % skins.size()], Vector3(sin(a) * 6.0, 0, -cos(a) * 6.0))


## Gegner der laufenden Runde kommen abwechselnd aus den beiden Toren.
func _spawn_round() -> void:
	for e in enemies:
		if e.is_inside_tree():
			e.queue_free()
	enemies.clear()
	_down.clear()
	for s in seats:
		s.lock = null
	phase = FIGHT
	field.trim(int(SeRun.cfg()["leftovers"]))
	director.reset(float(run.now()["gap"]))
	var list := run.foes()
	var edge := float(SeConfig.rules()["arenaRadius"]) - 0.6
	for i in list.size():
		var d: Dictionary = list[i][0]
		var side := 1.0 if i % 2 == 0 else -1.0
		var e := _spawn_foe(d, String(list[i][1]), bool(list[i][2]), String(d["look"]), Color(String(d["cloth"])), Color(String(d["skin"])),
			Vector3(side * (edge - 0.1 * i), 0, 1.1 * float(i / 2)))
		e.set_meta("type", String(list[i][3]))
	if view != null and hud != null:  # erste Runde: das Bild meldet sich in start() an
		for e in enemies:
			view.watch(e)
	round_started.emit(run.index)
	_log("round", str(run.index + 1))


func _spawn_foe(d: Dictionary, weapon_id: String, with_shield: bool, look: String, cloth: Color, skin: Color, at: Vector3) -> SeFighter:
	var e := SeFighter.new()
	var order := enemies.size()
	e.name = "Gegner%d_%d" % [run.index + 1, order + 1]
	add_child(e)
	e.visual = visual
	e.setup("enemy", float(d["hp"]), float(d["speed"]), weapon_id, with_shield, cloth, look, skin)
	e.configure(d)
	e.position = at
	e.facing = (nearest(at, players()).position - at).normalized()
	enemies.append(e)
	director.add(e, order)
	return e


func fighters() -> Array[SeFighter]:
	var out := players()
	out.append_array(enemies)
	return out


func players() -> Array[SeFighter]:
	var out: Array[SeFighter] = []
	for s in seats:
		out.append(s.fighter)
	return out


## Spieler, die noch stehen.
func living() -> Array[SeFighter]:
	return players().filter(func(f: SeFighter) -> bool: return f.alive())


func seat_of(f: SeFighter) -> SeSeat:
	for s in seats:
		if s.fighter == f:
			return s
	return null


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
	for s in seats:
		s.message_t = maxf(0.0, s.message_t - delta)
	_pace(delta / maxf(Engine.time_scale, 0.01))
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
	if entrance != null and entrance.joining():
		entrance.handle(e)
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("pause"):
		pause_menu.open()
		get_viewport().set_input_as_handled()
	elif entrance != null:
		if entrance.handle(e):
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		for s in seats:
			if SeInput.owns(s.device, e):
				s.cam.look(e as InputEventMouseMotion)
	elif e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_F10 and view != null:
		var lv := (SeQuality.level() + 1) % SeQuality.NAMES.size()
		SeQuality.save(lv)
		view.world.set_quality(lv)
		_say(("Grafik: %s – ganz nach Neustart" if SeQuality.needs_restart(lv) else "Grafik: %s") % SeQuality.NAMES[lv])
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		for s in seats:
			if SeInput.owns(s.device, e):
				s.cycle_lock(1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and phase != GIFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


## Controller weg: Pause, bis er wieder da ist. Meldet er sich unter anderer Nummer, übernimmt er den freien Platz.
func _joy_changed(id: int, connected: bool) -> void:
	if not coop or autoplay or SeInput.party.is_empty():
		return
	for s in seats:
		if s.device < 0:
			continue
		if not connected and s.device == id:
			s.rest()
			pause_menu.open()
		elif connected and s.device != id and not Input.get_connected_joypads().has(s.device) and not SeInput.party.has(id):
			s.device = id
			s.cam.device = id
			SeInput.party[s.index] = id
			SeInput.setup(id)


# --- Ablauf ------------------------------------------------------------------------

func step(delta: float) -> void:
	if result != "":
		# Nur die letzte Pose ausspielen. Nach dem Gong dürfen Verbluten,
		# ein laufender Griff oder ein Wurf das Ergebnis nicht mehr ändern.
		for f in fighters():
			f.finish_pose(delta)
		return
	if phase == GIFT:
		for f in players():
			f.finish_pose(delta)
		return
	time += delta
	stands.tick(delta)
	if phase == BREATHER:
		phase_t -= delta
		if phase_t <= 0.0:
			_offer()
			return
	for s in seats:
		s.act(delta)
	if coop:
		_help_up(delta)
	if phase == FIGHT:
		director.step(delta)
	for f in fighters():
		f.step(delta)
	grabs.step(delta)
	for e in enemies:
		if e.bled_out:
			_enemy_down(e, "%s verblutet" % e.name, false)
	_separate()
	hits.resolve(fighters())
	field.step(delta)
	flight.step(delta)
	_check_end()
	for s in seats:
		s.keep_lock()


func _help_up(delta: float) -> void:
	var helpers: Array[SeFighter] = []
	for s in seats:
		if s.helping:
			helpers.append(s.fighter)
	var up := rescue.step(helpers, players(), delta)
	if up != null:
		_say(tr("MSG_HELPED"), up)
		_crowd("parry")
		_sfx("cheer")
		_log("help", up.name)


## Gegner besiegt (Schlag oder verblutet): zählen, Menge, Waffen fallen.
func _enemy_down(t: SeFighter, detail: String, broke: bool) -> void:
	if _down.has(t):
		return
	_down[t] = true
	kills += 1
	run.fame += t.fame
	_crowd("killBreak" if broke else "kill")
	_log("kill", detail)
	_drop(t.weapon, t.position + Vector3(0.6, 0, 0))
	if t.shield != null:
		_drop(t.shield, t.position + Vector3(-0.6, 0, 0.3))
	t.weapon = SeWeapon.fists()
	t.shield = null


func _crowd(kind: String) -> void:
	stands.event(kind, run.favor_factor)


# --- Waffen am Boden und Geschenke der Menge -------------------------------------------

func _drop(w: SeWeapon, at: Vector3, from: Vector3 = Vector3.INF, node: Node3D = null, fly: float = -1.0, arc: float = -1.0) -> void:
	field.drop(w, at, from, node, fly, arc)


func nearest_pickup(at: Vector3, who: SeFighter = null) -> int:
	return field.nearest(at, who.can_hold if who != null else Callable())


func _take_pickup(f: SeFighter, i: int) -> void:
	var w := field.take(i)
	if SePickups.is_consumable(w):
		f.hp = minf(f.max_hp, f.hp + float(w.def()["heal"]))  # Brot: sofort gegessen
		_log("heal", f.name)
		return
	var old := f.equip(w)
	if old != null:
		_drop(old, f.position + Vector3(0.5, 0, 0.5))


## Etwas aus den Rängen in die Arena werfen (landet neben dem Spieler).
func _gift_drop(id: String) -> void:
	var off := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)).normalized() * 2.0
	var to := favorite if favorite != null and favorite.alive() else nearest(Vector3.ZERO, living())
	if to == null:
		return
	var at := to.position + off
	var from := at.normalized() * (float(SeConfig.rules()["arenaRadius"]) + 2.0) if at.length() > 0.1 else Vector3(0, 0, 15)
	_drop(SeWeapon.new(id), at, from)
	stats["gifts"] = int(stats["gifts"]) + 1
	_say(tr("MSG_GIFT") % tr(String(SeWeapons.def(id)["name"])), to)
	_log("gift", id)


# --- Werfen -------------------------------------------------------------------------------

## Wurf: auf einen Gegner (Ziel fixiert oder vorn in Reichweite), sonst in die Ränge.
## Rückgabe: true, wenn etwas geworfen wurde.
func throw_item(f: SeFighter, at_target: SeFighter = null, into_crowd: bool = false) -> bool:
	var target: Node3D = at_target
	var seat := seat_of(f)
	if target == null and seat != null and not into_crowd:
		var lock := seat.lock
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
	if seat_of(owner) == null:
		return
	favorite = owner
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
	if living().is_empty():
		result = "lost"
	elif phase == FIGHT and alive_enemies().is_empty():
		if duel or run.is_last():
			result = "won"
			if not duel:
				run.clear_round(crowd.favor)
		else:
			_win_round()
	if result != "" and not _ended:
		_ended = true
		for s in seats:
			s.rest()
			s.fighter.cheering = result == "won"
		if visual and not duel and not autoplay:
			new_best = run.save_best()
		if result == "won":
			_slow = 0.9
		_sfx("cheer")
		_log("end", "%s t=%.1f kills=%d hits=%d taken=%.0f parries=%d breaks=%d gifts=%d" % [result, time, kills,
			int(stats["hits"]), float(stats["taken"]), int(stats["parries"]), int(stats["breaks"]), int(stats["gifts"])])


# --- Runden und Gaben -----------------------------------------------------------------------

func _win_round() -> void:
	phase = BREATHER
	phase_t = float(SeRun.cfg()["breather"])
	chooser = 0
	for f in players():
		if f.alive():
			f.hp = minf(f.max_hp, f.hp + f.max_hp * float(SeRun.cfg()["heal"]))
			f.wounds.staunch()
		else:
			_return(f)
	var gain := run.clear_round(crowd.favor)
	_say(tr("MSG_ROUND_WON") % gain)
	_sfx("cheer")
	_slow = 0.7
	round_won.emit(run.index, gain)


## Gefallene kommen nach der Runde zurück, mit weniger Leben und wenigstens einer Waffe.
func _return(f: SeFighter) -> void:
	f.rise(float(SeRescue.cfg()["returnLife"]), 0.0)
	rescue.progress.erase(f)
	if f.weapon.is_fists():
		f.equip(SeWeapon.new(String(SeConfig.rules()["player"]["weapon"])))


## Gaben anbieten: mit Fenster wählt der Spieler, sonst nimmt der Selbstspieler die erste.
func _offer() -> void:
	phase = GIFT
	for s in seats:
		s.rest()
	var seat := seats[chooser]
	var ids := run.roll(rng, seat.fighter)
	if visual and not autoplay and not seat.has_bot():
		gift_wanted.emit(ids, seat)
	else:
		take_gift(ids[0])


func _gift_chosen(id: String) -> void:
	take_gift(id)
	if phase != GIFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func take_gift(id: String) -> void:
	if phase != GIFT or not run.offer.has(id):
		return
	run.take(id, seats[chooser].fighter)
	_log("boon", id)
	_sfx("block")
	if run.picks > 0:
		_offer()
		return
	if chooser + 1 < seats.size():
		chooser += 1
		run.refill()
		_offer()
		return
	run.next()
	_spawn_round()


func nearest(at: Vector3, list: Array[SeFighter]) -> SeFighter:
	var best: SeFighter = null
	for f in list:
		if best == null or f.position.distance_to(at) < best.position.distance_to(at):
			best = f
	return best


# --- Bild und Ton (nur mit Fenster) ------------------------------------------------------

## Meldung für alle oder (Koop) nur in der Bildhälfte eines Spielers.
func _say(text: String, who: SeFighter = null) -> void:
	var seat := seat_of(who) if coop and who != null else null
	if seat != null:
		seat.say(text)
		return
	message = text
	message_t = 2.5


func _hitstop(t: float) -> void:
	if not visual or not is_inside_tree():
		return
	_freeze = maxf(_freeze, t * (float(SeRescue.cfg()["hitstop"]) if coop else 1.0))
	Engine.time_scale = 0.05


## Trefferstopp und Zeitlupe ablaufen lassen (real = echte Sekunden).
func _pace(real: float) -> void:
	if _freeze <= 0.0 and _slow <= 0.0:
		return
	if _freeze > 0.0:
		_freeze -= real
	else:
		_slow -= real
	Engine.time_scale = 0.05 if _freeze > 0.0 else (0.3 if _slow > 0.0 else 1.0)


func _exit_tree() -> void:
	if _freeze > 0.0 or _slow > 0.0:
		Engine.time_scale = 1.0


func _shake(amount: float, who: SeFighter) -> void:
	var seat := seat_of(who)
	if seat == null or not visual:
		return
	if seat.cam != null:
		seat.cam.add_trauma(amount)
	SeInput.rumble(seat.device, amount * 0.6, amount, 0.12 + amount * 0.15)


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
