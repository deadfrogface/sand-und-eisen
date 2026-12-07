extends SeTestCase
## Abhängigkeitsregeln (Schutz gegen Rückfall, Details in ARCHITECTURE.md):
## - addons/<system> nutzt nur sich selbst und die erlaubten Systeme (ALLOWED), nie Spielcode (scripts/), Szenen, Optik,
##   Autoloads oder Dateien außerhalb von addons/.
## - Regeln und Abläufe des Spiels (scripts/core, scripts/flow) nutzen keine Optik (scripts/gfx, Welt, HUD, Kamera, Bild).

const ALLOWED := {
	"se_shared": [],
	"se_weapons": ["se_shared"],
	"se_crowd": ["se_shared"],
	"se_brain": ["se_shared"],
	"se_gore": ["se_shared", "se_weapons"],
	"se_pickup": ["se_shared", "se_weapons"],
	"se_throw": ["se_shared", "se_weapons"],
	"se_grab": ["se_shared"],
}
const VISUAL_DIRS := ["res://scripts/gfx"]
const VISUAL_FILES := ["res://scripts/world.gd", "res://scripts/hud.gd", "res://scripts/camera_rig.gd", "res://scripts/arena_view.gd"]


func _files(dir: String, out: Array[String]) -> Array[String]:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d: String in DirAccess.get_directories_at(dir):
		_files(dir + "/" + d, out)
	return out


## Code ohne Kommentare (ab „#“ bis Zeilenende).
func _code(path: String) -> String:
	var out := PackedStringArray()
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		var i := line.find("#")
		out.append(line if i < 0 else line.left(i))
	return "\n".join(out)


## class_name → Datei
func _classes(paths: Array[String]) -> Dictionary:
	var re := RegEx.create_from_string(r"(?m)^class_name\s+(\w+)")
	var out := {}
	for p in paths:
		var m := re.search(FileAccess.get_file_as_string(p))
		if m != null:
			out[m.get_string(1)] = p
	return out


func _used(code: String) -> Array[String]:
	var re := RegEx.create_from_string(r"\bSe[A-Z]\w*\b")
	var out: Array[String] = []
	for m in re.search_all(code):
		if not out.has(m.get_string()):
			out.append(m.get_string())
	return out


func test_addons_only_use_allowed_systems() -> void:
	var addon_files := _files("res://addons", [] as Array[String])
	var game_files := _files("res://scripts", [] as Array[String])
	var addon_cls := _classes(addon_files)
	var game_cls := _classes(game_files)
	check(addon_cls.size() >= 12 and game_cls.size() >= 10, "Klassen gefunden (%d Addon, %d Spiel)" % [addon_cls.size(), game_cls.size()])
	for system: String in DirAccess.get_directories_at("res://addons"):
		check(ALLOWED.has(system), "%s steht in der Regel-Tabelle" % system)
	for p in addon_files:
		var own := p.trim_prefix("res://addons/").get_slice("/", 0)
		var ok: Array = ALLOWED.get(own, []).duplicate()
		ok.append(own)
		var code := _code(p)
		for c in _used(code):
			if game_cls.has(c):
				check(false, "%s nutzt Spielcode %s" % [p, c])
			elif addon_cls.has(c):
				var other := String(addon_cls[c]).trim_prefix("res://addons/").get_slice("/", 0)
				check(ok.has(other), "%s nutzt %s aus %s (erlaubt: %s)" % [p, c, other, str(ok)])
		for m in RegEx.create_from_string(r"res://[\w/.]+").search_all(code):
			var path := m.get_string()
			var target := path.trim_prefix("res://addons/").get_slice("/", 0)
			var scan := path == "res://addons" or path == "res://addons/"  # Läufer durchsucht alle Addons nach Tests
			check(scan or (path.begins_with("res://addons/") and ok.has(target)), "%s lädt nur aus erlaubten Addons (%s)" % [p, path])
		check(not code.contains(".tscn") and not code.contains("/root/"), "%s: keine Szenen, keine Autoloads" % p)


func test_rules_and_flows_without_visuals() -> void:
	var visual: Array[String] = []
	for d in VISUAL_DIRS:
		_files(d, visual)
	visual.append_array(VISUAL_FILES)
	var vis_cls := _classes(visual)
	check(vis_cls.has("SeFx") and vis_cls.has("SeArenaView"), "Optik-Klassen gefunden")
	var logic: Array[String] = []
	_files("res://scripts/core", logic)
	_files("res://scripts/flow", logic)
	check(logic.size() >= 4, "Regel-/Ablaufdateien gefunden (%d)" % logic.size())
	for p in logic:
		for c in _used(_code(p)):
			check(not vis_cls.has(c), "%s nutzt Optik %s" % [p, c])
