class_name SeRun
extends RefCounted
## Ein Durchlauf (ohne Bild, Werte: config/rounds.json): Runden nacheinander, dazwischen Gaben der Menge, Ruhm als
## Punktzahl. Gute Stimmung am Rundenende bringt eine zweite Gabe. Die Arena fragt hier nur ab und wendet an.

const CONFIG := "res://config/rounds.json"
const BEST := "user://ruhm.cfg"

var index := 0  # laufende Runde (0 = erste)
var fame := 0
var picks := 0  # noch zu wählende Gaben
var earned := 0  # Gaben je Spieler nach dieser Runde
var coop := false  # zu zweit: mehr und zähere Gegner, eigener Bestwert
var offer: Array[String] = []
var taken: Array[String] = []
var favor_factor := 1.0


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


func count() -> int:
	return (cfg()["rounds"] as Array).size()


func now() -> Dictionary:
	return cfg()["rounds"][index]


func is_last() -> bool:
	return index >= count() - 1


## Pause zwischen zwei Angriffen der Gruppe in dieser Runde.
func gap() -> float:
	return float(now()["gap"]) * (float(cfg()["coop"]["gap"]) if coop else 1.0)


## Gegner der laufenden Runde als [Datensatz, Waffe, Schild].
func foes() -> Array:
	var out: Array = []
	var list: Array = now()["foes"]
	if coop:
		list = list + (cfg()["coop"]["foes"][index] as Array)
	for f: Array in list:
		var d: Dictionary = cfg()["types"][String(f[0])]
		if coop:
			d = d.duplicate()
			d["hp"] = float(d["hp"]) * float(cfg()["coop"]["hp"])
			d["poise"] = float(d["poise"]) * float(cfg()["coop"]["poise"])
			d["power"] = float(d["power"]) * float(cfg()["coop"]["power"])
		out.append([d, String(f[1]), bool(f[2]), String(f[0])])
	return out


## Runde geschafft: Ruhm gutschreiben, Zahl der Gaben festlegen. Rückgabe: Ruhm dieser Runde.
func clear_round(favor: float) -> int:
	var c := cfg()
	var gain := int(c["roundFame"]) * (index + 1) + int(favor * float(c["favorFame"]))
	fame += gain
	earned = 2 if favor >= float(c["secondGiftAt"]) else 1
	picks = earned
	return gain


## Neue Auswahl würfeln (verschiedene Gaben).
func roll(rng: RandomNumberGenerator, p: SeFighter) -> Array[String]:
	var pool: Array = (cfg()["gifts"] as Dictionary).keys()
	if p.hp >= p.max_hp * 0.95:
		pool.erase("salve")
	offer.clear()
	while offer.size() < int(cfg()["offer"]) and not pool.is_empty():
		offer.append(String(pool.pop_at(rng.randi() % pool.size())))
	return offer


## Gabe annehmen und auf den Kämpfer anwenden.
func take(id: String, p: SeFighter) -> void:
	var g: Dictionary = cfg()["gifts"][id]
	picks -= 1
	taken.append(id)
	if g.has("heal"):
		p.hp = minf(p.max_hp, p.hp + p.max_hp * float(g["heal"]))
	if g.has("max_hp"):
		p.max_hp += float(g["max_hp"])
		p.hp += float(g["max_hp"])
	p.power += float(g.get("power", 0.0))
	p.haste *= 1.0 - float(g.get("haste", 0.0))
	if g.has("speed"):
		p.base_speed *= 1.0 + float(g["speed"])
		p.speed *= 1.0 + float(g["speed"])
		p.dodge_ease *= 1.0 - float(g["dodge"])
	if g.has("gear"):
		p.equip(SeWeapon.new("sword"))
		p.equip(SeWeapon.new("shield"))
	favor_factor += float(g.get("favor", 0.0))


## Nächster Spieler wählt: gleich viele Gaben.
func refill() -> void:
	picks = earned


func next() -> void:
	index += 1


## Besten Durchlauf merken. Rückgabe: true bei neuem Rekord.
func save_best() -> bool:
	var file := ConfigFile.new()
	file.load(BEST)
	if fame <= int(file.get_value(_table(coop), "fame", 0)):
		return false
	file.set_value(_table(coop), "fame", fame)
	file.set_value(_table(coop), "round", index + 1)
	file.save(BEST)
	return true


static func best(p_coop: bool = false) -> int:
	var file := ConfigFile.new()
	return int(file.get_value(_table(p_coop), "fame", 0)) if file.load(BEST) == OK else 0


static func _table(p_coop: bool) -> String:
	return "koop" if p_coop else "best"
