class_name SeBrain
extends RefCounted
## Gegner-KI als reine Entscheidung (testbar): Wer den Angriffs-Token hat, greift an; die anderen halten Abstand und kreisen.
## Ohne Waffe holt sie sich eine vom Boden. Sieht sie einen Schlag kommen, blockt sie manchmal.

const APPROACH := "approach"
const CIRCLE := "circle"
const RETREAT := "retreat"
const ATTACK := "attack"
const HEAVY := "heavy"
const BLOCK := "block"
const FETCH := "fetch"


## s: dist, reach, has_token, ready, threatened, has_shield, fists, pickup_dist
static func decide(s: Dictionary, rng: RandomNumberGenerator) -> String:
	var ai: Dictionary = SeConfig.rules()["ai"]
	var dist := float(s["dist"])
	if bool(s.get("fists", false)) and float(s.get("pickup_dist", INF)) < float(ai["fetchRange"]):
		return FETCH
	if bool(s.get("threatened", false)) and dist < 3.0:
		var p := float(ai["blockChanceShield"]) if bool(s.get("has_shield", false)) else float(ai["blockChanceWeapon"])
		if rng.randf() < p:
			return BLOCK
	if bool(s.get("has_token", false)):
		if dist <= float(s["reach"]) + 0.2 and bool(s.get("ready", true)):
			return HEAVY if rng.randf() < float(ai["heavyChance"]) else ATTACK
		return APPROACH
	if dist < float(ai["keepAway"]):
		return RETREAT
	return APPROACH if dist > float(ai["circleFrom"]) else CIRCLE
