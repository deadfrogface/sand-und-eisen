class_name SeData
extends RefCounted
## Gemeinsamer Teil aller Systeme: lädt JSON-Konfiguration einmal (Zwischenspeicher je Pfad), danach nur lesen.
## Jedes System bringt seine eigene Datei mit (z. B. addons/se_gore/gore.json). Ein Spiel kann eine eigene Datei
## unterschieben, ohne das System anzufassen: SeData.redirect("res://addons/se_gore/gore.json", "res://config/gore.json").

static var _cache: Dictionary = {}  # Pfad → Dictionary
static var _redirect: Dictionary = {}  # Standardpfad → eigener Pfad


static func load_json(path: String) -> Dictionary:
	var p: String = _redirect.get(path, path)
	if not _cache.has(p):
		_cache[p] = _read(p)
	return _cache[p]


## Eigene Datei statt der mitgelieferten verwenden (vor dem ersten Lesen aufrufen).
static func redirect(default_path: String, own_path: String) -> void:
	_redirect[default_path] = own_path
	_cache.erase(own_path)


static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "fehlt: " + path)
	var d: Variant = JSON.parse_string(f.get_as_text())
	assert(d is Dictionary, "kein JSON-Objekt: " + path)
	return d
