class_name SeFighter
extends Node3D
## Ein Kämpfer (Spieler oder Gegner) mit Körper, Kopf, Waffe rechts, Schild links.
## Zustände: idle, windup, active, recover, block, dodge, jump, stagger, grab (hält jemanden), held (wird gehalten), dead. Bewegung ohne Physik-Engine (flacher Boden,
## Arena hält alle im Kreis) – dadurch deterministisch und headless testbar. Die Arena ruft step(delta) auf.

signal landed
signal swung(kind: String)
signal rebuilt  ## Neuer Körper (nur Bild).

const JUMP := "jump"
const IDLE := "idle"
const WINDUP := "windup"
const ACTIVE := "active"
const RECOVER := "recover"
const BLOCK := "block"
const DODGE := "dodge"
const STAGGER := "stagger"
const GRAB := "grab"
const HELD := "held"
const DEAD := "dead"

var team := "enemy"
var hp := 100.0
var max_hp := 100.0
var speed := 4.0
var weapon: SeWeapon = SeWeapon.fists()
var shield: SeWeapon = null
var state := IDLE
var motion := SeMotion.new()
var _duration := 0.0
var state_t := 0.0  # verbleibende Zeit im Zustand
var attack_kind := ""
var swing_hits: Array[SeFighter] = []
var facing := Vector3.FORWARD
var face_target := Vector3.ZERO  # gewünschte Blickrichtung (0 = Bewegungsrichtung)
var move_dir := Vector3.ZERO
var knock := Vector3.ZERO
var dodge_dir := Vector3.ZERO
var dodge_cd := 0.0
var iframes := 0.0
var block_age := 0.0
var flash := 0.0
var color := Color("8e2a22")
var visual := true

# Eigenheiten des Kämpfers (config/rules.json → player/enemy, config/rounds.json → types), gesetzt über configure
var power := 1.0  # Schadensfaktor
var tell := 0.0  # kürzestes Ausholen (leicht): so lange sieht man den Schlag kommen
var heavy_tell := 0.0
var calm := 1.0  # Faktor auf die Erholung
var haste := 1.0  # Faktor auf alle eigenen Schlagzeiten (kleiner = schneller)
var guard := 1.0  # Faktor auf die Blockchance der KI
var steady := 1.0  # Faktor auf eigenes Taumeln
var mercy := 0.0  # Schutzzeit nach einem Taumeln, gegen Dauerbetäubung
var poise := 0.0  # so lange nach einem Taumeln werfen leichte Treffer nicht noch einmal um
var _poise_t := 0.0
var can_parry := true
var leaps := false  # schwerer Schlag als Sprungangriff
var combo_max := 1
var combo := 0  # Schlag in der Folge (0 = erster)
var lunge := 0.0  # Ausfallschritt in m
var lunge_heavy := 0.0
var fame := 0
var dodge_ease := 1.0
var cheering := false  # Siegerpose (nur Bild)
var big_hit := false  # letzter Treffer war schwer (Bild)
var _dash := 0.0  # Tempo des laufenden Ausfallschritts

var look := "secutor"
var wounds := SeWounds.new()  # Verletzungen (addons/se_gore); die Felder unten reichen nur durch
var missing: Array[String]:  # abgetrennte Körperteile (SeGore.PARTS)
	get:
		return wounds.missing
var broken: Array[String]:  # gebrochene Teile ("head" = zertrümmert)
	get:
		return wounds.broken
var helmet: float:  # Haltbarkeit des Helms
	get:
		return wounds.helmet
	set(v):
		wounds.helmet = v
var bleed: float:  # Leben pro Sekunde
	get:
		return wounds.bleed
var helmet_broke: bool:  # beim letzten Kopftreffer zerbrochen
	get:
		return wounds.helmet_broke
var bled_out := false
var base_speed := 4.0
var skin := SeLook.SKIN
var body: SeBody
var _t := 0.0
var _dead_t := 0.0


func setup(p_team: String, p_hp: float, p_speed: float, weapon_id: String, with_shield: bool, p_color: Color, p_look: String = "secutor", p_skin: Color = SeLook.SKIN) -> void:
	look = p_look
	skin = p_skin
	team = p_team
	hp = p_hp
	max_hp = p_hp
	speed = p_speed
	base_speed = p_speed
	wounds = SeWounds.new(p_look)
	weapon = SeWeapon.new(weapon_id)
	shield = SeWeapon.new("shield") if with_shield else null
	color = p_color
	if visual:
		_build()


## Eigenheiten aus einem Datensatz übernehmen; was fehlt, bleibt neutral.
func configure(d: Dictionary) -> void:
	power = float(d.get("power", 1.0))
	tell = float(d.get("tell", 0.0))
	heavy_tell = float(d.get("heavyTell", tell))
	calm = float(d.get("calm", 1.0))
	guard = float(d.get("guard", 1.0))
	steady = float(d.get("steady", 1.0))
	mercy = float(d.get("mercy", 0.0))
	poise = float(d.get("poise", 0.0))
	can_parry = bool(d.get("parry", true))
	leaps = bool(d.get("leap", false))
	combo_max = int(d.get("combo", 1))
	lunge = float(d.get("lunge", 0.5))
	lunge_heavy = float(d.get("lungeHeavy", 0.9))
	fame = int(d.get("fame", 0))
	scale = Vector3.ONE * float(d.get("size", 1.0))


func alive() -> bool:
	return state != DEAD


## Gefallen, aber mit Kopf und einer Hand: ein Partner kann aufhelfen.
func can_rise() -> bool:
	return state == DEAD and bool(wounds.effects()["alive"])


## Wieder auf die Beine mit einem Anteil des Lebens. Wunden bleiben; nur wer daran starb, kommt unversehrt zurück.
func rise(share: float, shielded: float) -> void:
	if not bool(wounds.effects()["alive"]):
		wounds = SeWounds.new(look)
		if body != null:
			_build()
			rebuilt.emit()
	wounds.staunch()
	speed = base_speed * float(wounds.effects()["speed"])
	hp = max_hp * share
	bled_out = false
	attack_kind = ""
	combo = 0
	knock = Vector3.ZERO
	iframes = shielded
	_dead_t = 0.0
	rotation_degrees.x = 0.0
	position.y = 0.0
	_enter(IDLE, 0.0)


## Kann gerade eine neue Aktion beginnen.
func free_to_act() -> bool:
	return (state == IDLE or state == BLOCK) and motion.air_time <= 0.0


func acting() -> bool:
	return state == WINDUP or state == ACTIVE or state == RECOVER


# --- Aktionen ----------------------------------------------------------------------

func set_move(dir: Vector3) -> void:
	move_dir = Vector3(dir.x, 0.0, dir.z).limit_length(1.0)


## Zeiten des laufenden Schlags mit den Eigenheiten dieses Kämpfers: [Ausholen, Treffen, Erholen].
func timings(kind: String) -> Array[float]:
	var c: Dictionary = SeConfig.rules()["combo"]
	var t := SeCombat.timings(weapon, kind)
	if kind != SeCombat.BASH:
		t[0] = maxf(t[0] * haste, heavy_tell if kind == SeCombat.HEAVY else tell)
		if combo > 0:
			t[0] *= float(c["chainWindup"])
	t[2] *= calm * haste * (float(c["finisherRecover"]) if finisher() else 1.0)
	return t


## Letzter Schlag einer vollen Folge: härter, wirft weiter zurück, dauert länger.
func finisher() -> bool:
	return attack_kind == SeCombat.LIGHT and combo_max >= 3 and combo == combo_max - 1


## Kann in den nächsten Schlag der Folge übergehen (aus der Erholung heraus).
func can_chain() -> bool:
	return state == RECOVER and attack_kind == SeCombat.LIGHT and combo + 1 < combo_max \
		and phase() >= float(SeConfig.rules()["combo"]["cancelAt"])


## aim: Ziel für den Ausfallschritt (Vector3.INF = keins, Schlag auf der Stelle).
func try_attack(kind: String, aim: Vector3 = Vector3.INF) -> bool:
	var chain := can_chain() and kind != SeCombat.BASH
	if not free_to_act() and not chain:
		return false
	if kind == SeCombat.BASH and (shield == null or state != BLOCK):
		return false
	combo = combo + 1 if chain and kind == SeCombat.LIGHT else 0
	attack_kind = kind
	swing_hits.clear()
	var t := timings(kind)
	_dash = 0.0
	if aim != Vector3.INF and _legs_ok():
		var gap := Vector2(aim.x - position.x, aim.z - position.z).length() - reach().x * float(SeConfig.rules()["aim"]["keep"])
		_dash = clampf(gap, 0.0, lunge_heavy if kind == SeCombat.HEAVY else lunge) / (t[0] * 0.5 + t[1])
	_enter(WINDUP, t[0])
	return true


func set_block(on: bool) -> void:
	if on and state == IDLE and free_to_act():
		state = BLOCK
		block_age = 0.0
	elif not on and state == BLOCK:
		state = IDLE


func can_jump() -> bool:
	return free_to_act() and _legs_ok()


func try_jump() -> bool:
	if not can_jump():
		return false
	motion.launch(move_dir, speed)
	_enter(JUMP, motion.jump_duration())
	return true


func can_dodge() -> bool:
	return (free_to_act() or state == RECOVER) and dodge_cd <= 0.0 and _legs_ok()


func _legs_ok() -> bool:
	return bool(wounds.effects()["dodge"])


func try_dodge(dir: Vector3) -> bool:
	var d: Dictionary = SeConfig.rules()["dodge"]
	if not can_dodge():
		return false
	dodge_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if dodge_dir == Vector3.ZERO:
		dodge_dir = -facing
	iframes = float(d["iframes"])
	dodge_cd = float(d["time"]) + float(d["cooldown"]) * dodge_ease
	_enter(DODGE, float(d["time"]))
	return true


func reach() -> Vector2:
	return SeCombat.reach_of(weapon, attack_kind if attack_kind != "" else SeCombat.LIGHT)


## Treffer einstecken. Rückgabe: true, wenn tödlich.
func take_hit(res: Dictionary, from: Vector3) -> bool:
	if not alive():
		return false
	hp = maxf(0.0, hp - float(res["damage"]))
	big_hit = float(res["stagger"]) >= 0.5
	var away := position - from
	away.y = 0.0
	knock = away.normalized() * float(res["knock"])
	flash = 0.12 if float(res["damage"]) > 0.0 else 0.0
	if hp <= 0.0:
		_die()
		return true
	if float(res["stagger"]) > 0.0 and (_poise_t <= 0.0 or big_hit):
		stagger(float(res["stagger"]) * steady)
		iframes = maxf(iframes, state_t + mercy) if mercy > 0.0 else iframes
		_poise_t = state_t + poise
	return false


func stagger(t: float) -> void:
	if alive() and t > 0.0:
		_enter(STAGGER, t)


## Packen (Regel und Ablauf: addons/se_grab, scripts/flow/grab_flow.gd): beide hängen fest, bis der Ablauf löst.
func hold(t: float) -> void:
	set_block(false)
	attack_kind = ""
	_enter(GRAB, t)


func be_held(t: float) -> void:
	attack_kind = ""
	move_dir = Vector3.ZERO
	_enter(HELD, t)


## Griff löst sich: Halter frei (oder kurz in der Bewegung), Gehaltener wankt kurz oder ist frei.
func let_go(recover: float = 0.0) -> void:
	if state == GRAB:
		if recover > 0.0:
			_enter(RECOVER, recover)
		else:
			_enter(IDLE, 0.0)


func break_free(t: float) -> void:
	if state == HELD:
		if t > 0.0:
			_enter(STAGGER, t)
		else:
			_enter(IDLE, 0.0)


func block_front(from: Vector3) -> bool:
	var to := from - position
	to.y = 0.0
	if to.length() < 0.001:
		return true
	return rad_to_deg(facing.angle_to(to.normalized())) <= float(SeWeapons.cfg()["block"]["front"]) * 0.5


func defense() -> Dictionary:
	return {"blocking": state == BLOCK, "block_age": block_age if can_parry else INF, "shield": shield, "weapon": weapon}


func equip(w: SeWeapon) -> SeWeapon:
	## Neue Waffe in die Hand, Rückgabe: was dafür abgelegt wird (oder null; w selbst, wenn er sie nicht halten kann).
	## Mit nur einer brauchbaren Hand trägt er genau ein Teil; ohne linke Hand keinen Schild.
	var eff := wounds.effects()
	var hands := int(eff["hands"])
	var old: SeWeapon = null
	if w.id == "shield":
		if not bool(eff["left_hand"]):
			return w
		old = shield
		if hands == 1 and not weapon.is_fists():
			old = weapon  # eine Hand: Waffe und Schild nie zugleich, also war kein Schild da
			weapon = SeWeapon.fists()
		shield = w
	else:
		if hands == 0:
			return w
		old = weapon if not weapon.is_fists() else null
		weapon = w
		if hands == 1 and shield != null:
			old = shield
			shield = null
	_refresh_gear()
	return old


## Kann diese Waffe gerade aufgenommen werden?
func can_hold(id: String) -> bool:
	var eff := wounds.effects()
	if int(eff["hands"]) == 0:
		return false
	return not (id == "shield" and not bool(eff["left_hand"]))


## Lohnt sich das Aufheben? Wer schon einen Schild trägt, sucht keinen zweiten (sonst tauscht er endlos hin und her).
func wants(id: String) -> bool:
	return can_hold(id) and not (id == "shield" and shield != null)


## Körperteil abtrennen (Kurzform für injure).
func sever(part: String) -> Dictionary:
	return injure(part, SeGore.SEVER)


## Verletzung (SeGore.SEVER, BREAK, CRUSH). Rückgabe: {dropped: Array[SeWeapon], dead: bool}.
func injure(part: String, kind: String) -> Dictionary:
	var dropped: Array[SeWeapon] = []
	var was_alive := alive()
	if not wounds.add(part, kind):
		return {"dropped": dropped, "dead": false}
	var eff := wounds.effects()
	if not bool(eff["right_hand"]) and not weapon.is_fists():
		dropped.append(weapon)
		weapon = SeWeapon.fists()
	if not bool(eff["left_hand"]) and shield != null:
		dropped.append(shield)
		shield = null
	if int(eff["hands"]) == 1 and shield != null and not weapon.is_fists():
		dropped.append(shield)
		shield = null
	speed = base_speed * float(eff["speed"])
	if state == BLOCK and shield == null and weapon.is_fists():
		state = IDLE
	var dead := was_alive and not bool(eff["alive"])
	if dead:
		hp = 0.0
		_die()
	elif was_alive and SeGore.is_limb(part):
		_enter(STAGGER, SeWounds.stagger_for(kind))
	if body != null:
		_refresh_gear()
	return {"dropped": dropped, "dead": dead}


## Kopftreffer: Helm fängt ab (Regel in SeWounds). Rückgabe: Schaden, der durchkommt; zerbricht er, ist helmet_broke gesetzt.
func helmet_absorb(weapon_id: String, damage: float) -> float:
	var through := wounds.helmet_absorb(weapon_id, damage)
	if helmet_broke and body != null:
		body.break_helmet()
	return through


## Waffe (sonst Schild) werfen: aus der Hand, kurze Wurfbewegung. Rückgabe das Geworfene oder null.
func throw_item() -> SeWeapon:
	if not free_to_act():
		return null
	var w: SeWeapon = null
	if not weapon.is_fists():
		w = weapon
		weapon = SeWeapon.fists()
	elif shield != null:
		w = shield
		shield = null
	if w == null:
		return null
	state = IDLE
	attack_kind = "throw"
	_enter(RECOVER, float(SeThrows.cfg()["recover"]))
	_refresh_gear()
	return w


## Die Menge anfeuern: kurze, ungeschützte Pose.
func appeal() -> bool:
	if not free_to_act():
		return false
	state = IDLE
	attack_kind = "appeal"
	_enter(RECOVER, float(SeCrowd.cfg()["appealTime"]))
	return true


func drop_broken() -> Array[String]:
	## Zerbrochenes ablegen. Rückgabe: was zerbrach.
	var out: Array[String] = []
	if weapon.broken():
		out.append(weapon.id)
		weapon = SeWeapon.fists()
	if shield != null and shield.broken():
		out.append("shield")
		shield = null
	if not out.is_empty():
		_refresh_gear()
	return out


# --- Ablauf ------------------------------------------------------------------------

func step(delta: float) -> void:
	dodge_cd = maxf(0.0, dodge_cd - delta)
	iframes = maxf(0.0, iframes - delta)
	_poise_t = maxf(0.0, _poise_t - delta)
	flash = maxf(0.0, flash - delta)
	if state == BLOCK:
		block_age += delta
	if bleed > 0.0 and state != DEAD:
		hp = maxf(0.0, hp - bleed * delta)
		if hp <= 0.0:
			bled_out = true
			_die()
	if state != DEAD:
		state_t -= delta
		if state_t <= 0.0:
			_next()
	var v := Vector3.ZERO
	match state:
		IDLE, JUMP:
			v = move_dir * speed
		BLOCK:
			v = move_dir * speed * 0.45
		WINDUP:
			v = move_dir * speed * 0.25
		RECOVER:
			v = move_dir * speed * 0.35
		DODGE:
			v = dodge_dir * float(SeConfig.rules()["dodge"]["speed"])
		GRAB:
			v = move_dir * speed * float(SeGrab.cfg()["holderSlow"])
	var airborne := motion.air_time > 0.0
	motion.step(delta, v, state in [IDLE, BLOCK, WINDUP, RECOVER])
	if airborne and motion.air_time <= 0.0:
		landed.emit()
	v = motion.velocity
	if _dash > 0.0 and (state == ACTIVE or (state == WINDUP and phase() >= 0.5)):
		position += facing * _dash * delta
	position += (v + knock) * delta
	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	_t += delta
	_turn(delta, v)
	_animate(delta, v)


## Nach der Entscheidung auspendeln, ohne Schaden oder neue Aktionen auszulösen.
func finish_pose(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	if state != DEAD and state != IDLE:
		state_t -= delta
		if state_t <= 0.0:
			_enter(IDLE, 0.0)
			attack_kind = ""
	motion.step(delta, Vector3.ZERO, false)
	_t += delta
	_animate(delta, Vector3.ZERO)


func _turn(delta: float, v: Vector3) -> void:
	if state == DEAD or state == STAGGER or state == ACTIVE or state == HELD:
		return
	var want := face_target
	if want == Vector3.ZERO and state != DODGE:
		want = move_dir if move_dir.length_squared() > 0.01 else v
	if want == Vector3.ZERO:
		return
	want = Vector3(want.x, 0.0, want.z).normalized()
	# Gegner drehen beim Ausholen kaum noch nach: wer zur Seite geht, entkommt dem Schlag
	var rate := 12.0
	if state == WINDUP:
		rate = 16.0 if team == "player" else (4.0 if phase() < 0.6 else 0.8)
	facing = SeMotion.turn(facing, want, rate, delta)
	rotation.y = atan2(-facing.x, -facing.z)


func _enter(s: String, t: float) -> void:
	state = s
	state_t = t
	_duration = t


func _next() -> void:
	match state:
		WINDUP:
			_enter(ACTIVE, timings(attack_kind)[1])
			swung.emit(attack_kind)
		ACTIVE:
			_enter(RECOVER, timings(attack_kind)[2])
		RECOVER, STAGGER, DODGE, JUMP, GRAB, HELD:
			attack_kind = ""
			combo = 0
			_enter(IDLE, 0.0)
		_:
			state_t = 0.0


func _die() -> void:
	state = DEAD
	attack_kind = ""
	move_dir = Vector3.ZERO


# --- Aussehen ------------------------------------------------------------------------------

func _build() -> void:
	for c in get_children():
		c.queue_free()
	body = SeRig.new() if SeRig.available() else SeBody.new()
	add_child(body)
	body.build(look, color, skin)
	_refresh_gear()


func _refresh_gear() -> void:
	if body == null:
		return
	body.set_broken(broken)
	body.set_weapon(weapon.id)
	body.set_shield(shield != null)


## Verstrichener Anteil der echten Phase. Auch nach einem Waffenbruch stabil.
func phase() -> float:
	return 1.0 - clampf(state_t / maxf(_duration, 0.001), 0.0, 1.0)


## Sekunden seit Beginn der laufenden Phase.
func elapsed() -> float:
	return maxf(0.0, _duration - state_t)


## Pose aus dem Zustand, Aufblitzen bei Treffer, Abnutzung der Waffe, Fallen beim Tod.
func _animate(delta: float, v: Vector3) -> void:
	if body == null:
		return
	var local := transform.basis.inverse() * v
	var k := phase()
	body.position.y = motion.height
	body.animate(delta, {"state": state, "kind": attack_kind, "k": k, "speed": v.length(), "side": local.x,
		"forward": -local.z, "landing": motion.landing, "t": _t, "dur": _duration, "combo": combo, "leap": leaps,
		"big": big_hit, "cheer": cheering})
	body.set_flash(clampf(flash / 0.12, 0.0, 1.0))
	body.set_wear(1.0 - weapon.ratio())
	if state == DEAD and not body.tilt_on_death:
		_dead_t += delta
	elif state == DEAD:
		_dead_t += delta
		rotation_degrees.x = lerpf(rotation_degrees.x, 82.0, clampf(delta * 5.0, 0.0, 1.0))
		position.y = lerpf(position.y, -0.05, clampf(delta * 3.0, 0.0, 1.0))
	else:
		rotation_degrees.x = 0.0
