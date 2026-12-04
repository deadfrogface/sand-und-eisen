# se_gore – Verletzungen

Einstieg: `SeGore` (Regeln, rein rechnend). Zustand eines Körpers: `SeWounds`. Hängt an `se_shared` und `se_weapons`
(Waffenprofil `blade`/`blunt` aus `weapons.json`).

| Aufruf | Ergebnis |
|---|---|
| `SeGore.pick_part(art, fehlend, rng)` | getroffener Körperteil, gewichtet je Schlagart |
| `SeGore.trauma(waffe, art, teil, d, rng)` | `""`, `SEVER` (Klinge), `BREAK` / `CRUSH` (Wucht) |
| `SeGore.chance` / `blunt_chance` | Wahrscheinlichkeiten (Rüstung, tödlich, wenig Leben, Block) |
| `SeGore.helmet_hit`, `helmet_max` | Helm fängt ab, Wucht nutzt stärker ab |
| `SeGore.effects(fehlend, gebrochen)` | Hände, Tempo, Ausweichen, Bluten, lebt |
| `SeWounds.add(teil, art)`, `helmet_absorb`, `effects()` | Zustand eines Körpers fortschreiben |

Was beim Abtrennen fällt, fliegt oder spritzt, macht das Spiel (in Sand und Eisen: `SeHitFlow`, Aussehen `SeArenaView`).
Werte (`gore.json`): `enabled` (Altersfreigabe), `chance`, `targets`, `armor`, `blunt`, `helmet`, `bleed`, `legSpeed`,
`brokenLegSpeed`, `limbFly`, `staggerSever`/`staggerBreak`, `helmetWearPer`. Tests: `tests/test_gore_rules.gd`.
