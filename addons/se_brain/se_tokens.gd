class_name SeTokens
extends RefCounted
## Angriffs-Token: höchstens einer aus der Gruppe greift an. Nach seinem Schlag gibt er den Token ab und wartet eine
## zufällige Abklingzeit (brain.json → attackCooldown); der Nächste mit abgelaufener Zeit und kürzestem Weg bekommt ihn.

var holder: Object = null
var cooldowns: Dictionary = {}  # Mitglied → Sekunden bis zum nächsten Angriff
var gap := 0.0  # Pause der ganzen Gruppe nach jedem Angriff (Atempause für den Gegenüber)
var rest := 0.0  # verbleibende Pause
var swung: Dictionary = {}  # Mitglied → hat mit Token schon zugeschlagen


## Mitglied aufnehmen; order verteilt die ersten Angriffe (startCooldown + order × startCooldownStep).
func add(member: Object, order: int) -> void:
	var c := SeBrain.cfg()
	cooldowns[member] = float(c["startCooldown"]) + order * float(c["startCooldownStep"])


## Mitglied mit laufender Abklingzeit aus einer anderen Gruppe übernehmen.
func join(member: Object, cooldown: float) -> void:
	cooldowns[member] = cooldown


## Mitglied geht (andere Gruppe oder besiegt). Rückgabe: seine restliche Abklingzeit.
func leave(member: Object) -> float:
	var left := float(cooldowns.get(member, 0.0))
	cooldowns.erase(member)
	swung.erase(member)
	if holder == member:
		holder = null
	return left


## Token zurückgeben, neue Abklingzeit würfeln.
func release(rng: RandomNumberGenerator) -> void:
	var cd: Array = SeBrain.cfg()["attackCooldown"]
	cooldowns[holder] = rng.randf_range(float(cd[0]), float(cd[1]))
	swung.erase(holder)
	holder = null
	rest = gap * rng.randf_range(0.7, 1.3) if gap > 0.0 else 0.0


func cool(members: Array, delta: float) -> void:
	rest = maxf(0.0, rest - delta)
	for m: Object in members:
		cooldowns[m] = maxf(0.0, float(cooldowns.get(m, 0.0)) - delta)


## Token an den Nächsten mit abgelaufener Zeit vergeben. distance: (Mitglied) -> float.
func grant(candidates: Array, distance: Callable) -> Object:
	var best: Object = null
	if rest > 0.0:
		return null
	for m: Object in candidates:
		if float(cooldowns[m]) <= 0.0 and (best == null or float(distance.call(m)) < float(distance.call(best))):
			best = m
	holder = best
	return best


## Neue Gruppe: alles vergessen (gap bleibt).
func clear() -> void:
	holder = null
	rest = 0.0
	cooldowns.clear()
	swung.clear()


func mark_swung(member: Object) -> void:
	swung[member] = true


func has_swung(member: Object) -> bool:
	return bool(swung.get(member, false))
