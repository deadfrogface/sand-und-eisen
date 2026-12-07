class_name SeCombat
extends RefCounted
## Kampfregeln, rein rechnend (Werte: SeWeapons.cfg(), combat.json): Trefferzone, Schaden, Blocken (Schild, Waffe, Fäuste), Parieren, Abnutzung.

const LIGHT := "light"
const HEAVY := "heavy"
const BASH := "bash"


## Liegt das Ziel in Reichweite und im Schwung-Winkel vor dem Angreifer?
static func in_arc(from: Vector3, facing: Vector3, to: Vector3, reach: float, arc_deg: float) -> bool:
	var d := to - from
	d.y = 0.0
	if d.length() > reach:
		return false
	if d.length() < 0.001:
		return true
	var f := Vector3(facing.x, 0.0, facing.z)
	if f.length() < 0.001:
		return true
	return rad_to_deg(f.normalized().angle_to(d.normalized())) <= arc_deg * 0.5


## Zeiten eines Angriffs: [Ausholen, Treffen, Erholen].
static func timings(weapon: SeWeapon, kind: String) -> Array[float]:
	if kind == BASH:
		var s := SeWeapons.def("shield")
		return [float(s["bashWindup"]), float(s["bashActive"]), float(s["bashRecover"])]
	var w := weapon.def()
	var wind := float(w["heavyWindup"]) if kind == HEAVY else float(w["windup"])
	var rec := float(w["recover"]) * (float(SeWeapons.cfg()["heavyRecover"]) if kind == HEAVY else 1.0)
	return [wind, float(w["active"]), rec]


## Reichweite und Winkel eines Angriffs.
static func reach_of(weapon: SeWeapon, kind: String) -> Vector2:
	var w := SeWeapons.def("shield") if kind == BASH else weapon.def()
	return Vector2(float(w["range"]), float(w["arc"]))


## Treffer auswerten.
## defense: blocking (bool), block_age (Sekunden seit Hochnehmen), front (Treffer kommt von vorn), shield (SeWeapon oder null),
## weapon (SeWeapon des Verteidigers).
## Ergebnis: damage, stagger, knock, blocked, parried, attacker_stagger, attacker_wear (an Waffe bzw. Schild beim Stoß),
## defender_wear, defender_item ("shield" | "weapon" | "").
static func resolve(weapon: SeWeapon, kind: String, defense: Dictionary) -> Dictionary:
	var c := SeWeapons.cfg()
	var r: Dictionary = c["block"]
	var dmg: float
	var stagger: float
	var knock: float
	var wear: float
	if kind == BASH:
		var s := SeWeapons.def("shield")
		dmg = float(s["bashDmg"])
		stagger = float(s["bashStagger"])
		knock = float(c["bashKnock"])
		wear = float(s["bashCost"])
	else:
		var w := weapon.def()
		var heavy := kind == HEAVY
		dmg = float(w["heavy"] if heavy else w["dmg"])
		stagger = float(w["heavyStagger"] if heavy else w["stagger"])
		knock = float(w["heavyKnock"] if heavy else w["knock"])
		wear = float(w["cost"]) * (float(c["heavyWear"]) if heavy else 1.0)
	var out := {"damage": dmg, "stagger": stagger, "knock": knock, "blocked": false, "parried": false,
		"attacker_stagger": 0.0, "attacker_wear": wear, "defender_wear": 0.0, "defender_item": ""}
	if not bool(defense.get("blocking", false)) or not bool(defense.get("front", false)):
		return out
	out["blocked"] = true
	if float(defense.get("block_age", 99.0)) <= float(r["parryWindow"]):
		out["parried"] = true
		out["damage"] = 0.0
		out["stagger"] = 0.0
		out["knock"] = float(c["parryKnock"])
		out["attacker_stagger"] = float(r["parryStagger"])
		return out
	var shield: SeWeapon = defense.get("shield", null)
	var own: SeWeapon = defense.get("weapon", null)
	var reduce: float
	if shield != null and not shield.broken():
		reduce = float(SeWeapons.def("shield")["blockReduce"])
		out["defender_item"] = "shield"
		out["defender_wear"] = ceilf(dmg / float(c["shieldWearPer"]))
	elif own != null and not own.is_fists():
		reduce = float(r["weaponReduce"])
		out["defender_item"] = "weapon"
		out["defender_wear"] = float(r["weaponWear"])
	else:
		reduce = float(r["fistReduce"])
	out["damage"] = dmg * (1.0 - reduce)
	out["knock"] = knock * float(c["blockKnock"])
	# Schwere Schläge durchbrechen die Deckung ein Stück (Taumeln), leichte kaum.
	out["stagger"] = float(r["heavyGuardStagger"]) if kind == HEAVY else 0.0
	return out
