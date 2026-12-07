class_name SeGrab
extends RefCounted
## Packen und Finisher, reine Regel (Werte: grab.json, keine Szene, kein Spielcode):
## Packen geht nur von vorn und nah, und nur, wenn der andere wankt, wenig Leben hat oder ein Bein gebrochen ist.
## Gepackt kann er sich losreißen – je mehr Leben, desto eher. Finisher erst ab finisherHp; die Art hängt am Waffenprofil
## (Klinge → Kopf ab, Wucht → Schädel, ohne Waffe → Genick). Sonst gibt es einen Schlag aus dem Griff oder einen Wurf.

const CONFIG := "res://addons/se_grab/grab.json"
const BEHEAD := "behead"
const CRUSH := "crush"
const NECK := "neck"


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


## a/t: {pos: Vector3, facing: Vector3 (nur a), hands: int (nur a), staggered: bool, hp_ratio: float, legs_broken: bool, free: bool}
static func can_grab(a: Dictionary, t: Dictionary) -> bool:
	var c := cfg()
	if int(a.get("hands", 2)) == 0 or not bool(a.get("free", true)) or not bool(t.get("alive", true)):
		return false
	var to: Vector3 = (t["pos"] as Vector3) - (a["pos"] as Vector3)
	to.y = 0.0
	if to.length() > float(c["range"]):
		return false
	var facing: Vector3 = a["facing"]
	if to.length() > 0.01 and rad_to_deg(facing.angle_to(to.normalized())) > float(c["front"]) * 0.5:
		return false
	return bool(t.get("staggered", false)) or float(t.get("hp_ratio", 1.0)) <= float(c["lowHp"]) or bool(t.get("legs_broken", false))


## Chance, sich in delta Sekunden loszureißen.
static func escape_chance(hp_ratio: float, legs_broken: bool, delta: float) -> float:
	var c := cfg()
	var per_s := maxf(float(c["escapeMin"]), float(c["escapeBase"]) * clampf(hp_ratio, 0.0, 1.0))
	if legs_broken:
		per_s *= float(c["escapeHeldBroken"])
	return clampf(per_s * delta, 0.0, 1.0)


static func can_finish(hp_ratio: float) -> bool:
	return hp_ratio <= float(cfg()["finisherHp"])


## Art des Finishers nach Waffenprofil ("blade", "blunt", "none"); ohne Kopf bleibt nur der Wurf.
static func finisher(profile: String, has_head: bool) -> String:
	if not has_head:
		return ""
	return String((cfg()["kinds"] as Dictionary).get(profile, NECK))
