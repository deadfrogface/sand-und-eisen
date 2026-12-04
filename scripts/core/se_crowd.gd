class_name SeCrowd
extends RefCounted
## Gunst der Menge (0..100): Abwechslung zahlt sich aus – dieselbe Aktion hintereinander bringt jedes Mal nur halb so viel.
## Wer nichts tut, langweilt sie. Ab giftAt wirft die Menge eine Waffe in die Arena (kostet die Gunst).

var favor := 0.0
var recent: Array[String] = []
var idle := 0.0


func cfg() -> Dictionary:
	return SeConfig.rules()["crowd"]


## Ereignis melden; Rückgabe: tatsächliche Änderung.
func event(kind: String) -> float:
	var c := cfg()
	var gains: Dictionary = c["gains"]
	if not gains.has(kind):
		return 0.0
	var g := float(gains[kind])
	if g > 0.0:
		var reps := recent.count(kind)
		g *= pow(float(c["repeatFactor"]), reps)
		recent.append(kind)
		while recent.size() > int(c["memory"]):
			recent.remove_at(0)
		idle = 0.0
	var before := favor
	favor = clampf(favor + g, 0.0, 100.0)
	return favor - before


func tick(delta: float) -> void:
	idle += delta
	if idle > float(cfg()["idleAfter"]):
		favor = maxf(0.0, favor - float(cfg()["idleDecay"]) * delta)


func can_gift() -> bool:
	return favor >= float(cfg()["giftAt"])


## Geschenk einlösen: Gunst sinkt um giftAt, Rückgabe die Waffe (oder "", wenn es nicht reicht).
func take_gift(rng: RandomNumberGenerator) -> String:
	if not can_gift():
		return ""
	favor -= float(cfg()["giftAt"])
	var gifts: Array = cfg()["gifts"]
	return String(gifts[rng.randi() % gifts.size()])


## Stimmung 0..3 für Jubel und Animation.
func mood() -> int:
	return clampi(int(favor / 25.0), 0, 3)
