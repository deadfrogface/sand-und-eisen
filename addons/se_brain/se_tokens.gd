class_name SeTokens
extends RefCounted
## Angriffs-Token: höchstens einer aus der Gruppe greift an. Nach seinem Schlag gibt er den Token ab und wartet eine
## zufällige Abklingzeit (brain.json → attackCooldown); der Nächste mit abgelaufener Zeit und kürzestem Weg bekommt ihn.

var holder: Object = null
var cooldowns: Dictionary = {}  # Mitglied → Sekunden bis zum nächsten Angriff
var swung: Dictionary = {}  # Mitglied → hat mit Token schon zugeschlagen


## Mitglied aufnehmen; order verteilt die ersten Angriffe (startCooldown + order × startCooldownStep).
func add(member: Object, order: int) -> void:
	var c := SeBrain.cfg()
	cooldowns[member] = float(c["startCooldown"]) + order * float(c["startCooldownStep"])


## Token zurückgeben, neue Abklingzeit würfeln.
func release(rng: RandomNumberGenerator) -> void:
	var cd: Array = SeBrain.cfg()["attackCooldown"]
	cooldowns[holder] = rng.randf_range(float(cd[0]), float(cd[1]))
	swung.erase(holder)
	holder = null


func cool(members: Array, delta: float) -> void:
	for m: Object in members:
		cooldowns[m] = maxf(0.0, float(cooldowns.get(m, 0.0)) - delta)


## Token an den Nächsten mit abgelaufener Zeit vergeben. distance: (Mitglied) -> float.
func grant(candidates: Array, distance: Callable) -> Object:
	var best: Object = null
	for m: Object in candidates:
		if float(cooldowns[m]) <= 0.0 and (best == null or float(distance.call(m)) < float(distance.call(best))):
			best = m
	holder = best
	return best


func mark_swung(member: Object) -> void:
	swung[member] = true


func has_swung(member: Object) -> bool:
	return bool(swung.get(member, false))
