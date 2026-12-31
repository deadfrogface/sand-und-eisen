class_name SeBrain
extends RefCounted
## Einstieg des Systems „KI“ (addons/se_brain). Gegner-KI als reine Entscheidung (testbar, Werte in brain.json): Wer den Angriffs-Token hat, greift an; die anderen halten Abstand und kreisen.
## Ohne Waffe holt sie sich eine vom Boden. Sieht sie einen Schlag kommen, blockt sie manchmal.
## Wer den Token bekommt, verwaltet SeTokens. Hängt nur an se_shared.

const APPROACH := "approach"
const CIRCLE := "circle"
const RETREAT := "retreat"
const ATTACK := "attack"
const HEAVY := "heavy"
const BLOCK := "block"
const FETCH := "fetch"


const CONFIG := "res://addons/se_brain/brain.json"


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


## s: dist, reach, has_token, ready, threatened, has_shield, fists, pickup_dist, guard (Faktor auf die Blockchance)
static func decide(s: Dictionary, rng: RandomNumberGenerator) -> String:
	var ai := cfg()
	var dist := float(s["dist"])
	if bool(s.get("fists", false)) and float(s.get("pickup_dist", INF)) < float(ai["fetchRange"]):
		return FETCH
	if bool(s.get("threatened", false)) and dist < float(ai["blockRange"]):
		var p := float(ai["blockChanceShield"]) if bool(s.get("has_shield", false)) else float(ai["blockChanceWeapon"])
		if rng.randf() < p * float(s.get("guard", 1.0)):
			return BLOCK
	if bool(s.get("has_token", false)):
		if dist <= float(s["reach"]) + float(ai["reachSlack"]) and bool(s.get("ready", true)):
			return HEAVY if rng.randf() < float(ai["heavyChance"]) else ATTACK
		return APPROACH
	if dist < float(ai["keepAway"]):
		return RETREAT
	return APPROACH if dist > float(ai["circleFrom"]) else CIRCLE
