class_name SeCrowd
extends RefCounted
## Gunst der Menge (0..100), reine Regel (Werte: crowd.json): Abwechslung zahlt sich aus – dieselbe Aktion hintereinander bringt jedes Mal nur halb so viel.
## Wer nichts tut, langweilt sie. Ab giftAt wirft die Menge eine Waffe in die Arena (kostet die Gunst).

var favor := 0.0
var recent: Array[String] = []
var idle := 0.0
var boost_t := 0.0  # Sekunden, in denen die Menge doppelt zählt (nach dem Anfeuern)
var appeal_cd := 0.0


const CONFIG := "res://addons/se_crowd/crowd.json"


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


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
		if boost_t > 0.0:
			g *= float(c["boost"])
		recent.append(kind)
		while recent.size() > int(c["memory"]):
			recent.remove_at(0)
		idle = 0.0
	var before := favor
	favor = clampf(favor + g, 0.0, 100.0)
	return favor - before


func tick(delta: float) -> void:
	boost_t = maxf(0.0, boost_t - delta)
	appeal_cd = maxf(0.0, appeal_cd - delta)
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


## Die Menge anfeuern. Volle Gunst: sie wirft eine Waffe (kostet giftAt) und zählt eine Weile doppelt.
## Halbwegs gut gelaunt (smallGiftAt): vielleicht Brot oder eine Keule. Sonst nichts. Abklingzeit appealCooldown.
## Rückgabe: {ok, gift} – gift ist eine Waffen-/Gegenstands-ID oder "".
func appeal(rng: RandomNumberGenerator) -> Dictionary:
	var c := cfg()
	if appeal_cd > 0.0:
		return {"ok": false, "gift": ""}
	appeal_cd = float(c["appealCooldown"])
	idle = 0.0
	if can_gift():
		boost_t = float(c["boostTime"])
		return {"ok": true, "gift": take_gift(rng)}
	if favor >= float(c["smallGiftAt"]):
		var small: Array = c["smallGifts"]
		return {"ok": true, "gift": String(small[rng.randi() % small.size()])}
	return {"ok": true, "gift": ""}


## Etwas wird in die Ränge geworfen. Abgetrenntes begeistert, Waffen kaum. Rückgabe: Belohnung (ID) oder "".
func catch_item(id: String, rng: RandomNumberGenerator) -> String:
	var c := cfg()
	var gain := float(c["catch"].get(id, 2.0))
	var reps := recent.count("catch_" + id)
	gain *= pow(float(c["repeatFactor"]), reps)
	if boost_t > 0.0:
		gain *= float(c["boost"])
	recent.append("catch_" + id)
	while recent.size() > int(c["memory"]):
		recent.remove_at(0)
	idle = 0.0
	favor = clampf(favor + gain, 0.0, 100.0)
	if rng.randf() < float(c["catchReward"].get(id, 0.0)):
		var r: Array = c["rewards"]
		return String(r[rng.randi() % r.size()])
	return ""
