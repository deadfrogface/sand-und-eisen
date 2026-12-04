# se_shared – gemeinsamer Teil

Kleinster gemeinsamer Nenner aller Systeme unter `addons/`. Hängt an nichts.

- `SeData.load_json(pfad)` – lädt eine JSON-Datei einmal und gibt immer dasselbe Dictionary zurück.
- `SeData.redirect(standard, eigen)` – eigene Werte-Datei statt der mitgelieferten (vor dem ersten Lesen).
- `SeTestCase` – Basis für Tests (`check`, `check_eq`, `check_near`).
- `SeTestRunner.run(tree, ordner)` – läuft `test_*.gd` in den Ordnern und in `addons/*/tests`.
  Aufruf im Spiel: `godot --headless --path . -s res://tests/run_tests.gd`.
