class_name SeTestRunner
extends RefCounted
## Test-Läufer ohne Fremd-Addon: lädt test_*.gd aus den angegebenen Ordnern (und addons/*/tests), ruft jede Methode
## test_* auf und meldet die Anzahl. Ein Test ohne eine einzige Prüfung gilt als gescheitert (Skriptfehler).


## Rückgabe: Exit-Code (1, wenn ein Test fehlschlägt oder keine Tests gefunden wurden).
static func run(tree: SceneTree, dirs: PackedStringArray) -> int:
	var all := dirs.duplicate()
	for addon: String in DirAccess.get_directories_at("res://addons"):
		if DirAccess.dir_exists_absolute("res://addons/%s/tests" % addon):
			all.append("res://addons/%s/tests" % addon)
	var total := 0
	var failed := 0
	var checks := 0
	for dir: String in all:
		for f: String in DirAccess.get_files_at(dir):
			if not (f.begins_with("test_") and f.ends_with(".gd")):
				continue
			var label := dir.trim_prefix("res://") + "/" + f
			var sc: GDScript = load(dir + "/" + f)
			if sc == null or not sc.can_instantiate():
				print("FEHLER  %s laesst sich nicht laden" % label)
				failed += 1
				continue
			for m: Dictionary in sc.get_script_method_list():
				var name: String = m.name
				if not name.begins_with("test_"):
					continue
				var tc: SeTestCase = sc.new()
				tc.tree = tree
				var t0 := Time.get_ticks_msec()
				tc.call(name)
				total += 1
				checks += tc.checks
				if tc.checks == 0:
					tc.failures.append("keine Prüfung gelaufen (Skriptfehler?)")
				if tc.failures.is_empty():
					print("ok      %s::%s (%d ms)" % [label, name, Time.get_ticks_msec() - t0])
				else:
					failed += 1
					print("FEHLER  %s::%s" % [label, name])
					for msg in tc.failures:
						print("        - " + msg)
	print("TESTS: %d gelaufen, %d bestanden, %d fehlgeschlagen, %d Pruefungen" % [total, total - failed, failed, checks])
	return 1 if failed > 0 or total == 0 else 0
