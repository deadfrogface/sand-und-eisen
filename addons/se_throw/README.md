# se_throw – Werfen

Einstieg: `SeThrows` (Knoten). Hängt an `se_shared` und `se_weapons` (`SeWeapon`, `SeCombat.in_arc`).

- `launch(waffe, werfer, blickrichtung, ziel)` – ballistische Bahn aufs Ziel; ohne Ziel über die Mauer in die Ränge.
- `step(delta)` – Flug; Signale `hit(werfer, ziel, waffe)`, `into_stands(werfer, waffe)`, `landed(waffe, wo)`,
  `shattered(waffe, wo)`, `launched(eintrag)`.
- Vom Spiel gesetzt: `targets = func() -> Array`, `can_hit = func(werfer, ziel) -> bool`, `radius` (Mauer), `rng`,
  `visual` + `make_node = func(id) -> Node3D`.
- Regeln ohne Szene: `SeThrows.resolve_hit(waffe, geblockt)` → `damage`, `stagger`, `knock`, `shield_wear`;
  `SeThrows.pick_target(von, richtung, kandidaten)`.

Werte (`throw.json`): Tempo, Reichweite, Bogen, Schwerkraft, Trefferradius/-höhe, Erholzeit, KI-Wurf (`aiChance`, `aiRange`),
Ränge (`standsBeyond`, `standsHeight` …), Abnutzung beim Aufprall, Wurfschaden geblockt. Schaden je Waffe: `weapons.json` → `throwDmg`, `throwStagger`.
Tests: `tests/test_throws.gd`.
