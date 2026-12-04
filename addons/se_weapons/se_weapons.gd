class_name SeWeapons
extends RefCounted
## Einstieg des Systems „Waffen mit Haltbarkeit“ (addons/se_weapons).
## Katalog (weapons.json: Schaden, Reichweite, Zeiten, Haltbarkeit, Profil, Wurfwerte) und Kampfregeln (combat.json: Block,
## Parade, Abnutzung). Öffentliche Klassen: SeWeapon (eine Waffe), SeCombat (Treffer rechnen). Hängt nur an se_shared.

const WEAPONS := "res://addons/se_weapons/weapons.json"
const COMBAT := "res://addons/se_weapons/combat.json"


## Alle Waffen und Gegenstände nach ID.
static func all() -> Dictionary:
	return SeData.load_json(WEAPONS)


## Waffe nach ID; Unbekanntes wird zu Fäusten.
static func def(id: String) -> Dictionary:
	var a := all()
	return a[id] if a.has(id) else a["fists"]


## Kampfregeln (Block, Parade, Abnutzung).
static func cfg() -> Dictionary:
	return SeData.load_json(COMBAT)
