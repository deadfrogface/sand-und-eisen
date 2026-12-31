## Test-Läufer ohne Addon: godot --headless --path . -s res://tests/run_tests.gd
## Lädt alle res://tests/test_*.gd und res://addons/*/tests/test_*.gd, ruft jede Methode test_* auf und meldet die Anzahl.
## Exit-Code 1, wenn ein Test fehlschlägt oder keine Tests gefunden wurden.
extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	quit(SeTestRunner.run(self, PackedStringArray(["res://tests"])))
