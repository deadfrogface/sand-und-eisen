class_name SeRescue
extends RefCounted
## Aufhelfen im Koop (ohne Bild, Werte: config/rounds.json → coop): Wer fällt, bleibt liegen, bis der Partner lange genug
## neben ihm die Taste hält. Ein Treffer unterbricht, der Fortschritt läuft dann langsam zurück.

var progress: Dictionary = {}  # Gefallener → 0..1


static func cfg() -> Dictionary:
	return SeRun.cfg()["coop"]


## Gefallener in Reichweite, dem f gerade aufhelfen kann (oder null).
func near(f: SeFighter, team: Array[SeFighter]) -> SeFighter:
	if not f.free_to_act():
		return null
	for t in team:
		if t != f and t.can_rise() and t.position.distance_to(f.position) <= float(cfg()["helpRange"]):
			return t
	return null


func share(t: SeFighter) -> float:
	return float(progress.get(t, 0.0))


## Ein Schritt; helpers = wer gerade die Taste hält. Rückgabe: wer dadurch aufsteht (oder null).
func step(helpers: Array[SeFighter], team: Array[SeFighter], delta: float) -> SeFighter:
	var helped: SeFighter = null
	for f in helpers:
		var t := near(f, team)
		if t == null:
			continue
		helped = t
		f.set_block(false)
		f.set_move(Vector3.ZERO)
		f.face_target = t.position - f.position
		progress[t] = share(t) + delta / float(cfg()["helpTime"])
		if share(t) >= 1.0:
			progress.erase(t)
			t.rise(float(cfg()["helpLife"]), float(cfg()["helpShield"]))
			return t
	for t: SeFighter in progress.keys():
		if t != helped:
			progress[t] = maxf(0.0, share(t) - delta * 0.25)
	return null
