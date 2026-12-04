class_name SeGore
extends RefCounted
## Zerstückelung als reine Regel (testbar, ohne Szene): Welcher Körperteil wird getroffen, wird er abgetrennt, und was
## bedeutet das für den Kämpfer? Werte in config/rules.json → "gore". Aussehen macht scripts/gfx/body.gd (detach).
##
## Regeln:
## - Nur Klingen trennen ab (Chance je Waffe und Schlagart), Blocks und Paraden nie.
## - Tödliche Treffer und schwer Verletzte trennen deutlich öfter ab.
## - Den Kopf gibt es nur bei tödlichem Treffer oder wenig Leben (headNeeds).
## - Rüstung schützt ihr Teil (armor je Helm-/Rüstungsart, Faktor auf die Chance).
## - Folgen: Kopf = tot. Arm = was die Hand hielt fällt; ohne beide Arme ist der Kampf vorbei.
##   Bein = langsam, kein Ausweichen. Jeder Verlust blutet (Leben sinkt langsam).
## - Abgetrennte Arme und Beine bleiben als improvisierte Waffe („limb“) im Sand liegen.

const HEAD := "head"
const PARTS := ["head", "armR", "armL", "legR", "legL"]


static func cfg() -> Dictionary:
	return SeConfig.rules()["gore"]


static func enabled() -> bool:
	return bool(cfg().get("enabled", true))


## Getroffenen Körperteil auswählen (gewichtet nach Schlagart), fehlende Teile zählen nicht.
static func pick_part(kind: String, missing: Array, rng: RandomNumberGenerator) -> String:
	var t: Dictionary = cfg()["targets"].get(kind, cfg()["targets"]["light"])
	var total := 0.0
	for part: String in t:
		if not missing.has(part):
			total += float(t[part])
	if total <= 0.0:
		return ""
	var r := rng.randf() * total
	for part: String in t:
		if missing.has(part):
			continue
		r -= float(t[part])
		if r <= 0.0:
			return part
	return ""


## Chance, dass der Treffer den Teil abtrennt (0..1).
## d: hp_ratio (Leben nach dem Treffer, 0..1), lethal (bool), look (Rüstungsart), blocked (bool)
static func chance(weapon_id: String, kind: String, part: String, d: Dictionary) -> float:
	if not enabled() or part == "" or bool(d.get("blocked", false)):
		return 0.0
	var c: Dictionary = cfg()
	var per: Dictionary = c["chance"].get(weapon_id, {})
	var p := float(per.get(kind, 0.0))
	if p <= 0.0:
		return 0.0
	var lethal := bool(d.get("lethal", false))
	var low := float(d.get("hp_ratio", 1.0)) <= float(c["lowHp"])
	if part == HEAD and not (lethal or low):
		return 0.0
	if lethal:
		p += float(c["lethalBonus"])
	elif low:
		p += float(c["lowHpBonus"])
	var armor: Dictionary = c["armor"].get(String(d.get("look", "")), {})
	p *= 1.0 - float(armor.get(part, 0.0))
	return clampf(p, 0.0, 1.0)


## Ganzer Wurf: Rückgabe abgetrennter Teil oder "".
static func roll(weapon_id: String, kind: String, d: Dictionary, rng: RandomNumberGenerator) -> String:
	if not enabled() or bool(d.get("blocked", false)):
		return ""
	var per: Dictionary = cfg()["chance"].get(weapon_id, {})
	if float(per.get(kind, 0.0)) <= 0.0:
		return ""  # kein Würfeln, wenn die Waffe nie abtrennt (Zufallsfolge bleibt gleich)
	var part := pick_part(kind, d.get("missing", []), rng)
	if part == "":
		return ""
	return part if rng.randf() < chance(weapon_id, kind, part, d) else ""


## Folgen der fehlenden Teile.
static func effects(missing: Array) -> Dictionary:
	var c: Dictionary = cfg()
	var legs := int(missing.has("legR")) + int(missing.has("legL"))
	var arms := int(missing.has("armR")) + int(missing.has("armL"))
	return {
		"alive": not missing.has(HEAD) and arms < 2,
		"speed": pow(float(c["legSpeed"]), legs),
		"dodge": legs == 0,
		"hands": 2 - arms,
		"bleed": float(c["bleed"]) * missing.size(),
	}


static func is_limb(part: String) -> bool:
	return part.begins_with("arm") or part.begins_with("leg")
