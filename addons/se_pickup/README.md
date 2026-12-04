# se_pickup – Aufheben

Einstieg: `SePickups` (Knoten). Hängt an `se_shared` und `se_weapons` (`SeWeapon`).

- `drop(waffe, wo, von, knoten, flug, bogen)` – ablegen, optional mit Flugbahn (`von` + `flug` Sekunden, `bogen` Höhe).
  Fäuste und Zerbrochenes bleiben nicht liegen. Signal `dropped(eintrag)`.
- `nearest(wo, kann_halten)` / `in_reach(wo, kann_halten)` – nächster gelandeter Gegenstand; `kann_halten` ist ein
  Callable `(id) -> bool` aus dem Spiel (z. B. ohne linke Hand kein Schild).
- `take(i)` → `SeWeapon`, Signal `taken(eintrag)`. Tauschen (das Alte fällt daneben) und Essen (`is_consumable`, Wert `heal`)
  macht das Spiel.
- `step(delta)` – Flug und Drehen der Knoten. Aussehen kommt aus dem Spiel: `make_node = func(id) -> Node3D`, nur mit `visual`.
- `bounds = func(pos) -> pos` hält alles im Spielfeld.

Werte (`pickup.json`): `range` (Greifweite), `fly`/`arc` (Standard-Flug), `restHeight`, `spinFly`, `spinRest`.
Tests: `tests/test_pickups.gd`.
