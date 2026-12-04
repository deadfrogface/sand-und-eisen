class_name SeConfig
extends RefCounted
## Spielwerte aus config/*.json (Regeln, Waffen). Einmal geladen, danach nur gelesen.

static var _rules: Dictionary = {}
static var _weapons: Dictionary = {}


static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = _load("res://config/rules.json")
	return _rules


static func weapons() -> Dictionary:
	if _weapons.is_empty():
		_weapons = _load("res://config/weapons.json")
	return _weapons


## Waffe nach ID; Unbekanntes wird zu Fäusten.
static func weapon(id: String) -> Dictionary:
	var all := weapons()
	return all[id] if all.has(id) else all["fists"]


static func _load(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "fehlt: " + path)
	var d: Variant = JSON.parse_string(f.get_as_text())
	assert(d is Dictionary, "kein JSON-Objekt: " + path)
	return d
