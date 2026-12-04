class_name SeFighter
extends Node3D
## Ein Kämpfer (Spieler oder Gegner) als Greybox: Körper, Kopf, Waffe rechts, Schild links.
## Zustände: idle, windup, active, recover, block, dodge, stagger, dead. Bewegung ohne Physik-Engine (flacher Boden,
## Arena hält alle im Kreis) – dadurch deterministisch und headless testbar. Die Arena ruft step(delta) auf.

const IDLE := "idle"
const WINDUP := "windup"
const ACTIVE := "active"
const RECOVER := "recover"
const BLOCK := "block"
const DODGE := "dodge"
const STAGGER := "stagger"
const DEAD := "dead"

var team := "enemy"
var hp := 100.0
var max_hp := 100.0
var speed := 4.0
var weapon: SeWeapon = SeWeapon.fists()
var shield: SeWeapon = null
var state := IDLE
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

var _body: MeshInstance3D
var _head: MeshInstance3D
var _hand: Node3D
var _weapon_mesh: MeshInstance3D
var _shield_mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _weapon_base := Color.WHITE


func setup(p_team: String, p_hp: float, p_speed: float, weapon_id: String, with_shield: bool, p_color: Color) -> void:
	team = p_team
	hp = p_hp
	max_hp = p_hp
	speed = p_speed
	weapon = SeWeapon.new(weapon_id)
	shield = SeWeapon.new("shield") if with_shield else null
	color = p_color
	_build()


func alive() -> bool:
	return state != DEAD


## Kann gerade eine neue Aktion beginnen.
func free_to_act() -> bool:
	return state == IDLE or state == BLOCK


func acting() -> bool:
	return state == WINDUP or state == ACTIVE or state == RECOVER


# --- Aktionen ----------------------------------------------------------------------

func set_move(dir: Vector3) -> void:
	move_dir = Vector3(dir.x, 0.0, dir.z).limit_length(1.0)


func try_attack(kind: String) -> bool:
	if not free_to_act():
		return false
	if kind == SeCombat.BASH and (shield == null or state != BLOCK):
		return false
	attack_kind = kind
	swing_hits.clear()
	_enter(WINDUP, SeCombat.timings(weapon, kind)[0])
	return true


func set_block(on: bool) -> void:
	if on and state == IDLE:
		state = BLOCK
		block_age = 0.0
	elif not on and state == BLOCK:
		state = IDLE


func can_dodge() -> bool:
	return (free_to_act() or state == RECOVER) and dodge_cd <= 0.0


func try_dodge(dir: Vector3) -> bool:
	var d: Dictionary = SeConfig.rules()["dodge"]
	if not (free_to_act() or state == RECOVER) or dodge_cd > 0.0:
		return false
	dodge_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if dodge_dir == Vector3.ZERO:
		dodge_dir = -facing
	iframes = float(d["iframes"])
	dodge_cd = float(d["time"]) + float(d["cooldown"])
	_enter(DODGE, float(d["time"]))
	return true


func reach() -> Vector2:
	return SeCombat.reach_of(weapon, attack_kind if attack_kind != "" else SeCombat.LIGHT)


## Treffer einstecken. Rückgabe: true, wenn tödlich.
func take_hit(res: Dictionary, from: Vector3) -> bool:
	if not alive():
		return false
	hp = maxf(0.0, hp - float(res["damage"]))
	var away := position - from
	away.y = 0.0
	knock = away.normalized() * float(res["knock"])
	flash = 0.12 if float(res["damage"]) > 0.0 else 0.0
	if hp <= 0.0:
		_die()
		return true
	if float(res["stagger"]) > 0.0:
		_enter(STAGGER, float(res["stagger"]))
	return false


func stagger(t: float) -> void:
	if alive() and t > 0.0:
		_enter(STAGGER, t)


func block_front(from: Vector3) -> bool:
	var to := from - position
	to.y = 0.0
	if to.length() < 0.001:
		return true
	return rad_to_deg(facing.angle_to(to.normalized())) <= float(SeConfig.rules()["block"]["front"]) * 0.5


func defense() -> Dictionary:
	return {"blocking": state == BLOCK, "block_age": block_age, "shield": shield, "weapon": weapon}


func equip(w: SeWeapon) -> SeWeapon:
	## Neue Waffe in die Hand, Rückgabe: was vorher drin war.
	var old: SeWeapon
	if w.id == "shield":
		old = shield
		shield = w
	else:
		old = weapon
		weapon = w
	_refresh_gear()
	return old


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
	flash = maxf(0.0, flash - delta)
	if state == BLOCK:
		block_age += delta
	if state != DEAD:
		state_t -= delta
		if state_t <= 0.0:
			_next()
	var v := Vector3.ZERO
	match state:
		IDLE:
			v = move_dir * speed
		BLOCK:
			v = move_dir * speed * 0.45
		WINDUP:
			v = move_dir * speed * 0.25
		RECOVER:
			v = move_dir * speed * 0.35
		DODGE:
			v = dodge_dir * float(SeConfig.rules()["dodge"]["speed"])
	position += (v + knock) * delta
	knock = knock.move_toward(Vector3.ZERO, 14.0 * delta)
	_turn(delta, v)
	_animate()


func _turn(delta: float, v: Vector3) -> void:
	if state == DEAD or state == STAGGER or state == ACTIVE:
		return
	var want := face_target
	if want == Vector3.ZERO and v.length() > 0.1 and state != DODGE:
		want = v
	if want == Vector3.ZERO:
		return
	want = Vector3(want.x, 0.0, want.z).normalized()
	var rate := 4.0 if state == WINDUP else 12.0
	facing = facing.slerp(want, clampf(rate * delta, 0.0, 1.0)).normalized()
	rotation.y = atan2(-facing.x, -facing.z)


func _enter(s: String, t: float) -> void:
	state = s
	state_t = t


func _next() -> void:
	match state:
		WINDUP:
			_enter(ACTIVE, SeCombat.timings(weapon, attack_kind)[1])
		ACTIVE:
			_enter(RECOVER, SeCombat.timings(weapon, attack_kind)[2])
		RECOVER, STAGGER, DODGE:
			attack_kind = ""
			_enter(IDLE, 0.0)
		_:
			state_t = 0.0


func _die() -> void:
	state = DEAD
	attack_kind = ""
	move_dir = Vector3.ZERO


# --- Aussehen (Greybox) ------------------------------------------------------------------

func _build() -> void:
	for c in get_children():
		c.queue_free()
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color
	_mat.roughness = 0.8
	_body = MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.38
	cap.height = 1.5
	_body.mesh = cap
	_body.position.y = 0.75
	_body.material_override = _mat
	add_child(_body)
	_head = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	_head.mesh = sph
	_head.position = Vector3(0, 1.7, 0)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("c98f63")
	_head.material_override = skin
	add_child(_head)
	var helm := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.18
	hm.bottom_radius = 0.25
	hm.height = 0.22
	helm.mesh = hm
	helm.position = Vector3(0, 1.84, 0)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("b07a3a")
	bronze.metallic = 0.7
	bronze.roughness = 0.4
	helm.material_override = bronze
	add_child(helm)
	_hand = Node3D.new()
	_hand.position = Vector3(0.45, 1.1, 0)
	add_child(_hand)
	_weapon_mesh = MeshInstance3D.new()
	_hand.add_child(_weapon_mesh)
	_shield_mesh = MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.42
	sm.bottom_radius = 0.42
	sm.height = 0.07
	_shield_mesh.mesh = sm
	_shield_mesh.rotation_degrees = Vector3(90, 0, 0)
	_shield_mesh.position = Vector3(-0.5, 1.05, -0.15)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("7a4b26")
	_shield_mesh.material_override = wood
	add_child(_shield_mesh)
	_refresh_gear()


func _refresh_gear() -> void:
	if _weapon_mesh == null:
		return
	_shield_mesh.visible = shield != null
	var m := StandardMaterial3D.new()
	match weapon.id:
		"sword":
			var b := BoxMesh.new()
			b.size = Vector3(0.08, 0.06, 1.1)
			_weapon_mesh.mesh = b
			_weapon_mesh.position = Vector3(0, 0, -0.55)
			m.albedo_color = Color("c9c2b0")
			m.metallic = 0.8
			m.roughness = 0.3
		"club":
			var cy := CylinderMesh.new()
			cy.top_radius = 0.06
			cy.bottom_radius = 0.14
			cy.height = 1.0
			_weapon_mesh.mesh = cy
			_weapon_mesh.rotation_degrees = Vector3(90, 0, 0)
			_weapon_mesh.position = Vector3(0, 0, -0.5)
			m.albedo_color = Color("5e3b1e")
		_:
			_weapon_mesh.mesh = null
	_weapon_base = m.albedo_color
	_weapon_mesh.material_override = m


## Abnutzung sichtbar machen, Schwung andeuten, Treffer aufblitzen, Tod umfallen.
func _animate() -> void:
	if _mat == null:
		return
	_mat.emission_enabled = flash > 0.0
	_mat.emission = Color(1, 0.85, 0.6)
	_mat.emission_energy_multiplier = 2.0
	if _weapon_mesh.material_override is StandardMaterial3D:
		var wm := _weapon_mesh.material_override as StandardMaterial3D
		wm.albedo_color = _weapon_base.lerp(Color("3a2a1c"), 0.0 if weapon.ratio() > 0.5 else (0.5 - weapon.ratio()) * 1.4)
	var swing := 0.0
	var total := 1.0
	match state:
		WINDUP:
			total = SeCombat.timings(weapon, attack_kind)[0]
			swing = -70.0 * (1.0 - state_t / maxf(total, 0.01))
		ACTIVE:
			swing = 80.0
		RECOVER:
			total = SeCombat.timings(weapon, attack_kind)[2]
			swing = 80.0 * state_t / maxf(total, 0.01)
	_hand.rotation_degrees = Vector3(0, swing if attack_kind != SeCombat.BASH else 0.0, 0)
	if shield != null:
		_shield_mesh.position = Vector3(-0.25 if state == BLOCK else -0.5, 1.1, -0.45 if state == BLOCK else -0.15)
		_shield_mesh.rotation_degrees = Vector3(90, 0 if state == BLOCK else 70, 0)
	if state == DEAD:
		rotation_degrees.x = move_toward(rotation_degrees.x, -85.0, 6.0)
	elif state == STAGGER:
		rotation_degrees.x = 12.0
	else:
		rotation_degrees.x = 0.0
