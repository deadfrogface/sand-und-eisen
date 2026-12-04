# se_weapons – Waffen mit Haltbarkeit

Einstieg: `SeWeapons` (Katalog + Regeln). Hängt nur an `se_shared`.

| Klasse | Aufgabe |
|---|---|
| `SeWeapons` | `def(id)` (Unbekanntes = Fäuste), `all()`, `cfg()` (Kampfregeln) |
| `SeWeapon` | eine Waffe: `id`, `durability`, `wear(menge)` → bricht?, `broken()`, `ratio()`, `SeWeapon.fists()` |
| `SeCombat` | rein rechnend: `in_arc`, `timings`, `reach_of`, `resolve(waffe, art, abwehr)` → Schaden, Taumeln, Rückstoß, Block/Parade, Abnutzung |

Werte:
- `weapons.json` – je Waffe Schaden (`dmg`, `heavy`), Reichweite/Winkel, Zeiten, `durability`, `cost`, `profile` (`blade`/`blunt`/`none`, liest `se_gore`), Wurfwerte (`throwDmg`, `throwStagger`, liest `se_throw`), `heal` für Essbares.
- `combat.json` – `block` (Winkel, Paradefenster, Abzug je Abwehr), Faktoren für schwere Schläge und Schildstoß.

Eigene Werte: Datei kopieren, `SeData.redirect(SeWeapons.WEAPONS, "res://config/weapons.json")`.
Tests: `tests/test_weapons.gd`.
