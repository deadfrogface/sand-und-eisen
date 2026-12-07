class_name SeGore
extends RefCounted
## Einstieg des Systems „Verletzungen“ (addons/se_gore): reine Regel (testbar, ohne Szene). Werte in gore.json.
## Zustand eines Körpers: SeWounds. Hängt an se_shared und se_weapons (Waffenprofil aus weapons.json).
##
## Jeder Treffer trifft einen Körperteil (pick_part, gewichtet nach Schlagart). Was passiert, hängt vom Waffenprofil ab:
## - Klinge („blade“): kann abtrennen (sever). Arme, Beine, Kopf; den Kopf nur bei tödlichem Treffer oder wenig Leben.
## - Wucht („blunt“: Keule, Schild, Glieder, Köpfe): bricht Arme und Beine (break), zertrümmert den Kopf (crush) – aber
##   nur, wenn der Helm schon zerbrochen ist und der Treffer tödlich ist oder wenig Leben bleibt. Wucht nutzt Helme stärker ab.
## - Rüstung schützt ihr Teil: gegen Abtrennen voll (Faktor auf die Chance), gegen Brüche nur zur Hälfte.
## - Helm: fängt Kopftreffer ab (weniger Schaden), bis er zerbricht.
## Folgen (effects): Arm ab oder gebrochen = diese Hand ist nutzlos (Gehaltenes fällt), mit einer Hand nur ein Teil,
## beide Hände nutzlos = besiegt. Bein ab = viel langsamer, gebrochen = langsamer; beides: kein Ausweichen.
## Abgetrenntes blutet (Leben sinkt), Brüche nicht.

const HEAD := "head"
const SEVER := "sever"
const BREAK := "break"
const CRUSH := "crush"
const PARTS := ["head", "armR", "armL", "legR", "legL"]


const CONFIG := "res://addons/se_gore/gore.json"


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


static func enabled() -> bool:
	return bool(cfg().get("enabled", true))


static func profile(weapon_id: String) -> String:
	return String(SeWeapons.def(weapon_id).get("profile", "none"))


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


static func _armor(look: String, part: String) -> float:
	return float(cfg()["armor"].get(look, {}).get(part, 0.0))


## Chance fürs Abtrennen (Klinge), 0..1.
## d: hp_ratio (Leben nach dem Treffer, 0..1), lethal, look (Rüstungsart), blocked
static func chance(weapon_id: String, kind: String, part: String, d: Dictionary) -> float:
	if not enabled() or part == "" or bool(d.get("blocked", false)):
		return 0.0
	var c: Dictionary = cfg()
	var p := float(c["chance"].get(weapon_id, {}).get(kind, 0.0))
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
	p *= 1.0 - _armor(String(d.get("look", "")), part)
	return clampf(p, 0.0, 1.0)


## Chance für Bruch (Arm/Bein) oder Zertrümmern (Kopf) mit Wucht, 0..1.
## d zusätzlich: helmet (verbleibende Helm-Haltbarkeit), broken (schon gebrochene Teile)
static func blunt_chance(kind: String, part: String, d: Dictionary) -> float:
	if not enabled() or part == "" or bool(d.get("blocked", false)):
		return 0.0
	var b: Dictionary = cfg()["blunt"]
	var lethal := bool(d.get("lethal", false))
	var low := float(d.get("hp_ratio", 1.0)) <= float(cfg()["lowHp"])
	if part == HEAD:
		if float(d.get("helmet", 0.0)) > 0.0 or not (lethal or low):
			return 0.0
		return clampf(float(b["crush"].get(kind, 0.0)) + (float(b["lethalBonus"]) if lethal else 0.0), 0.0, 1.0)
	if (d.get("broken", []) as Array).has(part):
		return 0.0
	var p := float(b["break"].get(kind, 0.0))
	if p <= 0.0:
		return 0.0
	if lethal:
		p += float(b["lethalBonus"])
	p *= 1.0 - _armor(String(d.get("look", "")), part) * float(b["armorAgainstBreak"])
	return clampf(p, 0.0, 1.0)


## Verletzung für einen schon lokalisierten Treffer. Rückgabe "", SEVER, BREAK oder CRUSH.
static func trauma(weapon_id: String, kind: String, part: String, d: Dictionary, rng: RandomNumberGenerator) -> String:
	if not enabled() or part == "" or bool(d.get("blocked", false)):
		return ""
	match profile(weapon_id):
		"blade":
			if float(cfg()["chance"].get(weapon_id, {}).get(kind, 0.0)) <= 0.0:
				return ""
			return SEVER if rng.randf() < chance(weapon_id, kind, part, d) else ""
		"blunt":
			var p := blunt_chance(kind, part, d)
			if p <= 0.0:
				return ""
			if rng.randf() < p:
				return CRUSH if part == HEAD else BREAK
	return ""


## Helm bei einem Kopftreffer: x = durchkommender Schaden, y = Abnutzung des Helms.
static func helmet_hit(weapon_id: String, damage: float, helmet: float) -> Vector2:
	if helmet <= 0.0:
		return Vector2(damage, 0.0)
	var c: Dictionary = cfg()
	var wear := damage / float(c["helmetWearPer"]) * (float(c["bluntHelmetWear"]) if profile(weapon_id) == "blunt" else 1.0)
	return Vector2(damage * (1.0 - float(c["helmetReduce"])), wear)


static func helmet_max(look: String) -> float:
	return float(cfg()["helmet"].get(look, 0.0))


## Folgen fehlender und gebrochener Teile.
static func effects(missing: Array, broken: Array = []) -> Dictionary:
	var c: Dictionary = cfg()
	var legs_off := int(missing.has("legR")) + int(missing.has("legL"))
	var legs_broken := int(broken.has("legR") and not missing.has("legR")) + int(broken.has("legL") and not missing.has("legL"))
	var arm_r := missing.has("armR") or broken.has("armR")
	var arm_l := missing.has("armL") or broken.has("armL")
	var hands := 2 - int(arm_r) - int(arm_l)
	var limbs_off := 0
	for p: String in missing:
		if p != HEAD:
			limbs_off += 1
	return {
		"alive": not missing.has(HEAD) and not broken.has(HEAD) and hands > 0,
		"speed": pow(float(c["legSpeed"]), legs_off) * pow(float(c["brokenLegSpeed"]), legs_broken),
		"dodge": legs_off == 0 and legs_broken == 0,
		"hands": hands,
		"right_hand": not arm_r,
		"left_hand": not arm_l,
		"bleed": float(c["bleed"]) * limbs_off,
	}


static func is_limb(part: String) -> bool:
	return part.begins_with("arm") or part.begins_with("leg")
